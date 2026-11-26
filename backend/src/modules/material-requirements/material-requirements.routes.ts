import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { MeasurementUnit, RequirementStatus, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { ForbiddenError, NotFoundError } from '../../shared/errors/AppError';
import { parsePagination, sendSuccess } from '../../shared/utils/helpers';
import { matchingService } from '../matching/matching.service';

const router = Router();

const createRequirementSchema = z.object({
  categoryId: z.string().uuid(),
  wasteTypeId: z.string().uuid().optional(),
  title: z.string().trim().min(3).max(160),
  description: z.string().trim().min(5).max(2000),
  requiredQuantity: z.coerce.number().positive(),
  minAcceptableQty: z.coerce.number().nonnegative().default(0),
  maxAcceptableQty: z.coerce.number().positive().optional(),
  unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
  offeredPricePerUnit: z.coerce.number().nonnegative().optional(),
  isNegotiable: z.boolean().default(true),
  currency: z.string().trim().default('XAF'),
  preferredCity: z.string().trim().min(2).max(100),
  preferredLatitude: z.coerce.number().min(-90).max(90).optional(),
  preferredLongitude: z.coerce.number().min(-180).max(180).optional(),
  maxRadiusKm: z.coerce.number().positive().default(50),
  qualityRequirements: z.string().trim().max(500).optional(),
  validUntil: z.coerce.date().optional(),
});

const updateRequirementSchema = createRequirementSchema.partial().extend({
  status: z.nativeEnum(RequirementStatus).optional(),
});

/**
 * @openapi
 * /material-requirements:
 *   post:
 *     tags: [Material Requirements]
 *     summary: Publish a material need (Recycler, Compost/Biogas Producer, Buyer, Admin)
 */
router.post(
  '/',
  authenticate,
  authorizeRoles(
    RoleCode.RECYCLER,
    RoleCode.COMPOST_BIOGAS_PRODUCER,
    RoleCode.BUYER,
    RoleCode.ADMIN
  ),
  validate({ body: createRequirementSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const membership = await prisma.organisationMember.findFirst({
        where: { userId: req.user!.id },
        select: { organisationId: true },
      });

      const requirement = await prisma.materialRequirement.create({
        data: {
          ...req.body,
          requesterId: req.user!.id,
          organisationId: membership?.organisationId ?? null,
        },
        include: { category: true, wasteType: true, organisation: true },
      });

      await matchingService.computeMatchesForRequirement(requirement.id);

      sendSuccess(res, requirement, 'Material requirement published', 201);
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /material-requirements:
 *   get:
 *     tags: [Material Requirements]
 *     summary: List active material requirements
 */
router.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const mine = req.query.mine === 'true';
    const categoryId = req.query.categoryId as string | undefined;
    const city = (req.query.city as string)?.trim();

    const where: Record<string, unknown> = {
      deletedAt: null,
      ...(mine ? { requesterId: req.user!.id } : { status: RequirementStatus.ACTIVE }),
      ...(categoryId ? { categoryId } : {}),
      ...(city ? { preferredCity: { contains: city, mode: 'insensitive' } } : {}),
    };

    const [items, total] = await Promise.all([
      prisma.materialRequirement.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          category: true,
          wasteType: true,
          organisation: { select: { id: true, name: true, verificationStatus: true, type: true } },
          requester: { select: { id: true, fullName: true } },
        },
      }),
      prisma.materialRequirement.count({ where }),
    ]);

    sendSuccess(res, items, 'Material requirements retrieved', 200, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (err) {
    next(err);
  }
});

router.get('/:id', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const reqItem = await prisma.materialRequirement.findUnique({
      where: { id: String(req.params.id) },
      include: {
        category: true,
        wasteType: true,
        organisation: true,
        requester: { select: { id: true, fullName: true } },
        matchingOps: {
          orderBy: { score: 'desc' },
          include: {
            listing: { include: { images: true, category: true, wasteType: true } },
          },
        },
      },
    });
    if (!reqItem || reqItem.deletedAt) throw new NotFoundError('Material requirement not found');
    sendSuccess(res, reqItem);
  } catch (err) {
    next(err);
  }
});

router.patch('/:id', authenticate, validate({ body: updateRequirementSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const existing = await prisma.materialRequirement.findUnique({ where: { id: String(req.params.id) } });
    if (!existing || existing.deletedAt) throw new NotFoundError('Material requirement not found');
    if (existing.requesterId !== req.user!.id && !req.user!.roles.includes(RoleCode.ADMIN)) {
      throw new ForbiddenError('You cannot edit another user\'s material requirement');
    }

    const updated = await prisma.materialRequirement.update({
      where: { id: existing.id },
      data: req.body,
      include: { category: true, wasteType: true },
    });
    sendSuccess(res, updated, 'Material requirement updated');
  } catch (err) {
    next(err);
  }
});

export default router;
