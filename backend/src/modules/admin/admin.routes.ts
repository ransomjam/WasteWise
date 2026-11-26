import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { ComplaintStatus, RoleCode, UserStatus, VerificationStatus, WasteDivision, SourceSeparationBin } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { NotFoundError } from '../../shared/errors/AppError';
import { parsePagination, sendSuccess } from '../../shared/utils/helpers';
import { recordAuditLog } from '../../shared/utils/audit';
import { computePlatformImpact } from '../analytics/analytics.routes';

const router = Router();

// Strictly protect ALL admin routes with server-side RBAC
router.use(authenticate, authorizeRoles(RoleCode.ADMIN));

const updateUserStatusSchema = z.object({
  status: z.nativeEnum(UserStatus),
  reason: z.string().trim().max(400).optional(),
});

const reviewVerificationSchema = z.object({
  status: z.enum([VerificationStatus.VERIFIED, VerificationStatus.REJECTED]),
  isAuthorisedHazardous: z.boolean().optional(),
  reviewNotes: z.string().trim().max(500).optional(),
});

const resolveComplaintSchema = z.object({
  status: z.nativeEnum(ComplaintStatus),
  resolutionNotes: z.string().trim().min(3).max(1000),
});

const createCategorySchema = z.object({
  slug: z.string().trim().min(2).max(60),
  name: z.string().trim().min(2).max(100),
  subtitle: z.string().trim().min(2).max(150),
  description: z.string().trim().min(5).max(500),
  division: z.nativeEnum(WasteDivision),
  sourceBin: z.nativeEnum(SourceSeparationBin),
  iconName: z.string().trim().default('recycling'),
  requiresAuthorised: z.boolean().default(false),
});

/**
 * @openapi
 * /admin/dashboard:
 *   get:
 *     tags: [Admin]
 *     summary: Platform overview dashboard for Administrators
 */
router.get('/dashboard', async (_req: Request, res: Response, next: NextFunction) => {
  try {
    const [
      totalUsers,
      pendingVerifications,
      totalListings,
      totalCollections,
      openDisputes,
      impact,
    ] = await Promise.all([
      prisma.user.count({ where: { deletedAt: null } }),
      prisma.organisation.count({ where: { verificationStatus: VerificationStatus.PENDING } }),
      prisma.wasteListing.count({ where: { deletedAt: null } }),
      prisma.collectionRequest.count(),
      prisma.complaint.count({ where: { status: { in: [ComplaintStatus.OPEN, ComplaintStatus.UNDER_REVIEW] } } }),
      computePlatformImpact('all'),
    ]);

    sendSuccess(res, {
      summary: {
        totalUsers,
        pendingVerifications,
        totalListings,
        totalCollections,
        openDisputes,
      },
      impact,
    });
  } catch (err) {
    next(err);
  }
});

router.get('/users', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const search = (req.query.search as string)?.trim();
    const where: Record<string, unknown> = {
      deletedAt: null,
      ...(search
        ? {
            OR: [
              { fullName: { contains: search, mode: 'insensitive' } },
              { email: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const [users, total] = await Promise.all([
      prisma.user.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        select: {
          id: true,
          email: true,
          phone: true,
          fullName: true,
          status: true,
          producerSubType: true,
          createdAt: true,
          userRoles: { include: { role: { select: { code: true, name: true } } } },
        },
      }),
      prisma.user.count({ where }),
    ]);

    sendSuccess(res, users, 'Users retrieved', 200, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (err) {
    next(err);
  }
});

router.patch('/users/:id/status', validate({ body: updateUserStatusSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const user = await prisma.user.findUnique({ where: { id: String(req.params.id) } });
    if (!user) throw new NotFoundError('User not found');

    const updated = await prisma.user.update({
      where: { id: user.id },
      data: { status: req.body.status },
      select: { id: true, email: true, fullName: true, status: true },
    });

    await recordAuditLog({
      actorId: req.user!.id,
      action: 'USER_STATUS_UPDATED',
      entityType: 'User',
      entityId: user.id,
      summary: `Status changed to ${req.body.status}. ${req.body.reason ?? ''}`.trim(),
    });

    sendSuccess(res, updated, 'User status updated');
  } catch (err) {
    next(err);
  }
});

router.patch(
  '/organisations/:id/verification',
  validate({ body: reviewVerificationSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const org = await prisma.organisation.findUnique({ where: { id: String(req.params.id) } });
      if (!org) throw new NotFoundError('Organisation not found');

      const updated = await prisma.$transaction(async (tx) => {
        await tx.organisationVerification.updateMany({
          where: { organisationId: org.id, status: VerificationStatus.PENDING },
          data: {
            status: req.body.status,
            reviewNotes: req.body.reviewNotes,
            reviewedById: req.user!.id,
            reviewedAt: new Date(),
          },
        });
        return tx.organisation.update({
          where: { id: org.id },
          data: {
            verificationStatus: req.body.status,
            ...(req.body.isAuthorisedHazardous !== undefined
              ? { isAuthorisedHazardous: req.body.isAuthorisedHazardous }
              : {}),
          },
        });
      });

      await recordAuditLog({
        actorId: req.user!.id,
        action: 'ORG_VERIFICATION_REVIEWED',
        entityType: 'Organisation',
        entityId: org.id,
        summary: `Verification set to ${req.body.status}`,
      });

      sendSuccess(res, updated, 'Organisation verification updated');
    } catch (err) {
      next(err);
    }
  }
);

router.post('/waste/categories', validate({ body: createCategorySchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const category = await prisma.wasteCategory.create({ data: req.body });
    sendSuccess(res, category, 'Waste category created', 201);
  } catch (err) {
    next(err);
  }
});

router.get('/listings', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const [items, total] = await Promise.all([
      prisma.wasteListing.findMany({
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: { category: true, wasteType: true, producer: { select: { id: true, fullName: true } } },
      }),
      prisma.wasteListing.count(),
    ]);
    sendSuccess(res, items, 'All listings retrieved', 200, { page, limit, total, totalPages: Math.ceil(total / limit) });
  } catch (err) {
    next(err);
  }
});

router.get('/collections', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const [items, total] = await Promise.all([
      prisma.collectionRequest.findMany({
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          listing: { select: { title: true } },
          producer: { select: { fullName: true } },
          collector: { select: { fullName: true } },
        },
      }),
      prisma.collectionRequest.count(),
    ]);
    sendSuccess(res, items, 'All collections retrieved', 200, { page, limit, total, totalPages: Math.ceil(total / limit) });
  } catch (err) {
    next(err);
  }
});

router.get('/transactions', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const [items, total] = await Promise.all([
      prisma.transaction.findMany({
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: { seller: { select: { fullName: true } }, buyer: { select: { fullName: true } }, payments: true },
      }),
      prisma.transaction.count(),
    ]);
    sendSuccess(res, items, 'All transactions retrieved', 200, { page, limit, total, totalPages: Math.ceil(total / limit) });
  } catch (err) {
    next(err);
  }
});

router.patch('/complaints/:id', validate({ body: resolveComplaintSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const updated = await prisma.complaint.update({
      where: { id: String(req.params.id) },
      data: {
        status: req.body.status,
        resolutionNotes: req.body.resolutionNotes,
        resolvedById: req.user!.id,
        resolvedAt: new Date(),
      },
    });
    sendSuccess(res, updated, 'Dispute / complaint updated');
  } catch (err) {
    next(err);
  }
});

router.get('/reports', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const period = (req.query.period as string) || 'year';
    const [impact, auditLogs] = await Promise.all([
      computePlatformImpact(period),
      prisma.auditLog.findMany({ orderBy: { createdAt: 'desc' }, take: 50, include: { actor: { select: { fullName: true, email: true } } } }),
    ]);
    sendSuccess(res, {
      generatedAt: new Date().toISOString(),
      period,
      impact,
      recentAuditLogs: auditLogs,
    });
  } catch (err) {
    next(err);
  }
});

export default router;
