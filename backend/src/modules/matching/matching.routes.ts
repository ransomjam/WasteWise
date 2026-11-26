import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { MaterialRequestStatus, MeasurementUnit, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { BadRequestError, ForbiddenError, NotFoundError } from '../../shared/errors/AppError';
import { sendSuccess } from '../../shared/utils/helpers';
import { matchingService } from './matching.service';
import { createAndDispatchNotification } from '../../shared/utils/notifier';

const router = Router();

const createMaterialRequestSchema = z.object({
  listingId: z.string().uuid(),
  requirementId: z.string().uuid().optional(),
  requestedQuantity: z.coerce.number().positive(),
  unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
  proposedPricePerUnit: z.coerce.number().nonnegative().optional(),
  currency: z.string().default('XAF'),
  message: z.string().trim().max(1000).optional(),
});

const respondRequestSchema = z.object({
  status: z.enum([
    MaterialRequestStatus.ACCEPTED,
    MaterialRequestStatus.REJECTED,
    MaterialRequestStatus.NEGOTIATING,
  ]),
  counterOfferPrice: z.coerce.number().nonnegative().optional(),
  counterOfferNotes: z.string().trim().max(600).optional(),
});

/**
 * @openapi
 * /matching/opportunities:
 *   get:
 *     tags: [Matching]
 *     summary: Get supply-demand matching opportunities for the authenticated user
 */
router.get('/opportunities', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const opportunities = await prisma.matchingOpportunity.findMany({
      where: {
        OR: [
          { listing: { producerId: req.user!.id } },
          { requirement: { requesterId: req.user!.id } },
        ],
      },
      orderBy: { score: 'desc' },
      take: 30,
      include: {
        listing: {
          include: {
            category: true,
            wasteType: true,
            images: { take: 1 },
            producer: { select: { id: true, fullName: true } },
          },
        },
        requirement: {
          include: {
            category: true,
            wasteType: true,
            organisation: { select: { id: true, name: true, verificationStatus: true, type: true } },
            requester: { select: { id: true, fullName: true } },
          },
        },
      },
    });
    sendSuccess(res, opportunities);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /matching/listings/{id}:
 *   get:
 *     tags: [Matching]
 *     summary: Compute and return matching receivers for a specific waste listing
 */
router.get('/listings/:id', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const listing = await prisma.wasteListing.findUnique({ where: { id: String(req.params.id) } });
    if (!listing || listing.deletedAt) throw new NotFoundError('Listing not found');

    await matchingService.computeMatchesForListing(listing.id);

    const matches = await prisma.matchingOpportunity.findMany({
      where: { listingId: listing.id },
      orderBy: { score: 'desc' },
      include: {
        requirement: {
          include: {
            organisation: { select: { id: true, name: true, verificationStatus: true, type: true } },
            requester: { select: { id: true, fullName: true } },
          },
        },
      },
    });
    sendSuccess(res, matches);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /matching/requests:
 *   post:
 *     tags: [Matching]
 *     summary: Submit a material purchase/recovery offer on a waste listing
 */
router.post('/requests', authenticate, validate({ body: createMaterialRequestSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const listing = await prisma.wasteListing.findUnique({ where: { id: req.body.listingId } });
    if (!listing || listing.deletedAt) throw new NotFoundError('Waste listing not found');
    if (listing.producerId === req.user!.id) {
      throw new BadRequestError('You cannot submit a material request for your own listing');
    }

    const request = await prisma.materialRequest.create({
      data: {
        ...req.body,
        requesterId: req.user!.id,
        producerId: listing.producerId,
      },
      include: {
        listing: { select: { id: true, title: true, listingCode: true } },
        requester: { select: { id: true, fullName: true } },
      },
    });

    await createAndDispatchNotification({
      userId: listing.producerId,
      type: 'OFFER_RECEIVED',
      title: 'New material offer received',
      body: `${req.user!.fullName} requested ${request.requestedQuantity} ${request.unit} of ${listing.title}.`,
      entityType: 'material_request',
      entityId: request.id,
    });

    sendSuccess(res, request, 'Material offer submitted', 201);
  } catch (err) {
    next(err);
  }
});

router.get('/requests', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const requests = await prisma.materialRequest.findMany({
      where: {
        OR: [{ requesterId: req.user!.id }, { producerId: req.user!.id }],
      },
      orderBy: { createdAt: 'desc' },
      include: {
        listing: { include: { images: { take: 1 }, category: true } },
        requester: { select: { id: true, fullName: true } },
        producer: { select: { id: true, fullName: true } },
      },
    });
    sendSuccess(res, requests);
  } catch (err) {
    next(err);
  }
});

router.patch(
  '/requests/:id/respond',
  authenticate,
  validate({ body: respondRequestSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const existing = await prisma.materialRequest.findUnique({ where: { id: String(req.params.id) } });
      if (!existing) throw new NotFoundError('Material request not found');

      const isParticipant =
        existing.producerId === req.user!.id ||
        existing.requesterId === req.user!.id ||
        req.user!.roles.includes(RoleCode.ADMIN);

      if (!isParticipant) {
        throw new ForbiddenError('You cannot respond to this offer');
      }

      const updated = await prisma.$transaction(async (tx) => {
        const resReq = await tx.materialRequest.update({
          where: { id: existing.id },
          data: {
            status: req.body.status,
            counterOfferPrice: req.body.counterOfferPrice,
            counterOfferNotes: req.body.counterOfferNotes,
            respondedAt: new Date(),
          },
        });

        if (req.body.status === MaterialRequestStatus.ACCEPTED) {
          await tx.wasteListing.update({
            where: { id: existing.listingId },
            data: { status: 'RESERVED' },
          });
        }

        return resReq;
      });

      const notifyUserId =
        req.user!.id === existing.producerId ? existing.requesterId : existing.producerId;

      await createAndDispatchNotification({
        userId: notifyUserId,
        type: 'OFFER_UPDATED',
        title: `Offer ${req.body.status.toLowerCase()}`,
        body: `Material offer status updated to ${req.body.status}.`,
        entityType: 'material_request',
        entityId: updated.id,
      });

      sendSuccess(res, updated, 'Offer updated');
    } catch (err) {
      next(err);
    }
  }
);

export default router;
