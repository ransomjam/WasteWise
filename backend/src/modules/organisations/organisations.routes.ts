import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { OrganisationType, RoleCode, VerificationStatus } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { ForbiddenError, NotFoundError } from '../../shared/errors/AppError';
import { sendSuccess } from '../../shared/utils/helpers';
import { recordAuditLog } from '../../shared/utils/audit';

const router = Router();

const createOrgSchema = z.object({
  name: z.string().trim().min(2).max(160),
  type: z.nativeEnum(OrganisationType),
  registrationNumber: z.string().trim().max(80).optional(),
  taxId: z.string().trim().max(80).optional(),
  email: z.string().trim().email().optional(),
  phone: z.string().trim().max(25).optional(),
  website: z.string().trim().url().optional(),
  description: z.string().trim().max(1000).optional(),
  acceptedCategories: z.array(z.string()).default([]),
  minCapacityKg: z.number().nonnegative().optional(),
  maxCapacityKg: z.number().positive().optional(),
  isAuthorisedHazardous: z.boolean().default(false),
});

const updateOrgSchema = createOrgSchema.partial();

const submitVerificationSchema = z.object({
  documentType: z.string().trim().min(2).max(80),
  documentUrl: z.string().trim().min(5),
  licenseNumber: z.string().trim().max(100).optional(),
  submittedNotes: z.string().trim().max(600).optional(),
});

/**
 * @openapi
 * /organisations:
 *   post:
 *     tags: [Organisations]
 *     summary: Register an organisation for the current user
 */
router.post('/', authenticate, validate({ body: createOrgSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const org = await prisma.organisation.create({
      data: {
        ...req.body,
        // Never allow self-granting hazardous authorisation without admin verification
        isAuthorisedHazardous: false,
        members: {
          create: { userId: req.user!.id, memberRole: 'OWNER' },
        },
      },
      include: { members: true, verifications: true },
    });

    await recordAuditLog({
      actorId: req.user!.id,
      action: 'ORGANISATION_CREATED',
      entityType: 'Organisation',
      entityId: org.id,
      summary: `Created organisation ${org.name}`,
    });

    sendSuccess(res, org, 'Organisation registered successfully', 201);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /organisations/me:
 *   get:
 *     tags: [Organisations]
 *     summary: Get organisations belonging to authenticated user
 */
router.get('/me', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const memberships = await prisma.organisationMember.findMany({
      where: { userId: req.user!.id },
      include: {
        organisation: {
          include: {
            verifications: { orderBy: { createdAt: 'desc' } },
            addresses: true,
          },
        },
      },
    });
    sendSuccess(
      res,
      memberships.map((m) => ({ ...m.organisation, memberRole: m.memberRole }))
    );
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /organisations/me:
 *   patch:
 *     tags: [Organisations]
 *     summary: Update primary organisation of authenticated user
 */
router.patch('/me', authenticate, validate({ body: updateOrgSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const membership = await prisma.organisationMember.findFirst({
      where: { userId: req.user!.id, memberRole: { in: ['OWNER', 'MANAGER'] } },
    });
    if (!membership) {
      throw new NotFoundError('No managed organisation found for this account');
    }

    const { isAuthorisedHazardous: _ignore, ...safeBody } = req.body;
    const updated = await prisma.organisation.update({
      where: { id: membership.organisationId },
      data: safeBody,
    });
    sendSuccess(res, updated, 'Organisation updated');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /organisations/{id}/verification:
 *   post:
 *     tags: [Organisations]
 *     summary: Submit verification documents for an organisation
 */
router.post(
  '/:id/verification',
  authenticate,
  validate({ body: submitVerificationSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const orgId = String(req.params.id);
      const membership = await prisma.organisationMember.findFirst({
        where: { organisationId: orgId, userId: req.user!.id },
      });
      if (!membership && !req.user!.roles.includes(RoleCode.ADMIN)) {
        throw new ForbiddenError('You are not a member of this organisation');
      }

      const [verification] = await prisma.$transaction([
        prisma.organisationVerification.create({
          data: {
            organisationId: orgId,
            ...req.body,
            status: VerificationStatus.PENDING,
          },
        }),
        prisma.organisation.update({
          where: { id: orgId },
          data: { verificationStatus: VerificationStatus.PENDING },
        }),
      ]);

      sendSuccess(res, verification, 'Verification submitted for review', 201);
    } catch (err) {
      next(err);
    }
  }
);

router.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const type = req.query.type as OrganisationType | undefined;
    const orgs = await prisma.organisation.findMany({
      where: {
        deletedAt: null,
        ...(type ? { type } : {}),
      },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
    sendSuccess(res, orgs);
  } catch (err) {
    next(err);
  }
});

export default router;
