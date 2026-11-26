import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { EnvironmentalReportType, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { sendSuccess } from '../../shared/utils/helpers';

export const feedbackRouter = Router();
export const complaintsRouter = Router();

const createFeedbackSchema = z.object({
  targetUserId: z.string().uuid().optional(),
  entityType: z.string().trim().max(50).optional(),
  entityId: z.string().uuid().optional(),
  rating: z.coerce.number().int().min(1).max(5),
  comment: z.string().trim().min(3).max(1000),
});

const createComplaintSchema = z.object({
  collectionRequestId: z.string().uuid().optional(),
  transactionId: z.string().uuid().optional(),
  category: z.string().trim().min(2).max(60).default('OTHER'),
  reportType: z.nativeEnum(EnvironmentalReportType).optional(),
  subject: z.string().trim().min(3).max(160),
  description: z.string().trim().min(10).max(2000),
  locationText: z.string().trim().max(200).optional(),
  evidenceImageUrl: z.string().optional(),
});

feedbackRouter.post('/', authenticate, validate({ body: createFeedbackSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const item = await prisma.feedback.create({
      data: { ...req.body, authorId: req.user!.id },
      include: { author: { select: { id: true, fullName: true } } },
    });
    sendSuccess(res, item, 'Feedback submitted', 201);
  } catch (err) {
    next(err);
  }
});

feedbackRouter.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const items = await prisma.feedback.findMany({
      where: isAdmin
        ? {}
        : { OR: [{ authorId: req.user!.id }, { targetUserId: req.user!.id }] },
      orderBy: { createdAt: 'desc' },
      take: 50,
      include: {
        author: { select: { id: true, fullName: true } },
        targetUser: { select: { id: true, fullName: true } },
      },
    });
    sendSuccess(res, items);
  } catch (err) {
    next(err);
  }
});

complaintsRouter.post('/', authenticate, validate({ body: createComplaintSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const complaint = await prisma.complaint.create({
      data: { ...req.body, reporterId: req.user!.id },
    });
    sendSuccess(res, complaint, 'Report / complaint submitted', 201);
  } catch (err) {
    next(err);
  }
});

complaintsRouter.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const items = await prisma.complaint.findMany({
      where: isAdmin ? {} : { reporterId: req.user!.id },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
    sendSuccess(res, items);
  } catch (err) {
    next(err);
  }
});
