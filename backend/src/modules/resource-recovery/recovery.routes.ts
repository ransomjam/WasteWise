import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { ProcessingStatus, RecoveryMethod, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { BadRequestError, ForbiddenError } from '../../shared/errors/AppError';
import { parsePagination, sendSuccess } from '../../shared/utils/helpers';

const router = Router();

const createRecoverySchema = z.object({
  collectionRequestId: z.string().uuid().optional(),
  organisationId: z.string().uuid().optional(),
  categoryId: z.string().uuid(),
  wasteTypeId: z.string().uuid().optional(),
  recoveryMethod: z.nativeEnum(RecoveryMethod),
  processingStatus: z.nativeEnum(ProcessingStatus).default(ProcessingStatus.COMPLETED),
  inputQuantityKg: z.coerce.number().positive(),
  outputQuantityKg: z.coerce.number().nonnegative(),
  outputProductName: z.string().trim().max(160).optional(),
  notes: z.string().trim().max(800).optional(),
  recoveryDate: z.coerce.date().optional(),
});

/**
 * @openapi
 * /recovery/records:
 *   post:
 *     tags: [Resource Recovery]
 *     summary: Log a verified resource recovery processing record
 */
router.post(
  '/records',
  authenticate,
  authorizeRoles(
    RoleCode.RECYCLER,
    RoleCode.COMPOST_BIOGAS_PRODUCER,
    RoleCode.COLLECTOR,
    RoleCode.ADMIN
  ),
  validate({ body: createRecoverySchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      let orgId = req.body.organisationId;
      if (!orgId) {
        const membership = await prisma.organisationMember.findFirst({
          where: { userId: req.user!.id },
        });
        if (!membership) {
          throw new BadRequestError('Please register an organisation before logging resource recovery');
        }
        orgId = membership.organisationId;
      }

      const category = await prisma.wasteCategory.findUnique({ where: { id: req.body.categoryId } });
      if (!category) throw new BadRequestError('Invalid waste category');

      if (category.requiresAuthorised) {
        const org = await prisma.organisation.findUnique({ where: { id: orgId } });
        if (!org?.isAuthorisedHazardous && !req.user!.roles.includes(RoleCode.ADMIN)) {
          throw new ForbiddenError(
            'Specialised and hazardous waste recovery may only be logged by authorised organisations'
          );
        }
      }

      const record = await prisma.resourceRecoveryRecord.create({
        data: {
          ...req.body,
          organisationId: orgId,
          recordedById: req.user!.id,
        },
        include: {
          organisation: { select: { id: true, name: true } },
          category: true,
          wasteType: true,
        },
      });

      sendSuccess(res, record, 'Resource recovery recorded', 201);
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /recovery/records:
 *   get:
 *     tags: [Resource Recovery]
 *     summary: List resource recovery records
 */
router.get('/records', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const mine = req.query.mine === 'true';
    const method = req.query.method as RecoveryMethod | undefined;

    const where: Record<string, unknown> = {
      ...(mine ? { recordedById: req.user!.id } : {}),
      ...(method ? { recoveryMethod: method } : {}),
    };

    const [items, total] = await Promise.all([
      prisma.resourceRecoveryRecord.findMany({
        where,
        skip,
        take: limit,
        orderBy: { recoveryDate: 'desc' },
        include: {
          organisation: { select: { id: true, name: true, verificationStatus: true } },
          category: true,
          wasteType: true,
          recordedBy: { select: { id: true, fullName: true } },
        },
      }),
      prisma.resourceRecoveryRecord.count({ where }),
    ]);

    sendSuccess(res, items, 'Recovery records retrieved', 200, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (err) {
    next(err);
  }
});

export default router;
