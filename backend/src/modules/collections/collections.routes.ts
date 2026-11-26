import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { CollectionStatus, ListingStatus, MeasurementUnit, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { BadRequestError, ForbiddenError, NotFoundError } from '../../shared/errors/AppError';
import { generateCode, parsePagination, sendSuccess } from '../../shared/utils/helpers';
import { createAndDispatchNotification } from '../../shared/utils/notifier';
import { recordAuditLog } from '../../shared/utils/audit';

const router = Router();

const createCollectionSchema = z.object({
  listingId: z.string().uuid(),
  receiverId: z.string().uuid().optional(),
  receivingOrganisationId: z.string().uuid().optional(),
  pickupLocationText: z.string().trim().min(2).max(250),
  deliveryLocationText: z.string().trim().max(250).optional(),
  scheduledDate: z.coerce.date(),
  preferredTimeWindow: z.string().trim().min(3).max(80).default('9:00 AM - 12:00 PM'),
  estimatedQuantity: z.coerce.number().positive(),
  unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
  specialInstructions: z.string().trim().max(600).optional(),
});

const updateStatusSchema = z.object({
  status: z.nativeEnum(CollectionStatus),
  note: z.string().trim().max(500).optional(),
  etaMinutes: z.coerce.number().int().nonnegative().optional(),
  latitude: z.coerce.number().min(-90).max(90).optional(),
  longitude: z.coerce.number().min(-180).max(180).optional(),
});

const assignCollectorSchema = z.object({
  collectorId: z.string().uuid().optional(),
  action: z.enum(['ASSIGN', 'ACCEPT', 'REJECT']).default('ACCEPT'),
  notes: z.string().trim().max(500).optional(),
});

const weighingSchema = z.object({
  stage: z.enum(['PICKUP', 'DELIVERY']).default('PICKUP'),
  actualWeight: z.coerce.number().positive(),
  unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
  discrepancyNotes: z.string().trim().max(500).optional(),
  evidenceImageUrl: z.string().trim().optional(),
});

const deliverySchema = z.object({
  deliveredQuantity: z.coerce.number().positive(),
  unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
  destinationName: z.string().trim().min(2).max(200),
  recipientName: z.string().trim().max(120).optional(),
  recipientNotes: z.string().trim().max(500).optional(),
  evidenceUrls: z.array(z.string().min(1)).max(5).optional(),
});

const confirmDeliverySchema = z.object({
  confirmedQuantity: z.coerce.number().positive().optional(),
  notes: z.string().trim().max(500).optional(),
});

const ALLOWED_TRANSITIONS: Record<CollectionStatus, CollectionStatus[]> = {
  REQUESTED: ['ASSIGNED', 'ACCEPTED', 'CANCELLED'],
  ASSIGNED: ['ACCEPTED', 'SCHEDULED', 'CANCELLED', 'REQUESTED'],
  ACCEPTED: ['SCHEDULED', 'IN_PROGRESS', 'CANCELLED'],
  SCHEDULED: ['IN_PROGRESS', 'CANCELLED'],
  IN_PROGRESS: ['COLLECTED', 'WEIGHED', 'CANCELLED', 'DISPUTED'],
  COLLECTED: ['WEIGHED', 'IN_TRANSIT', 'DISPUTED'],
  WEIGHED: ['IN_TRANSIT', 'DELIVERED', 'DISPUTED'],
  IN_TRANSIT: ['DELIVERED', 'DISPUTED'],
  DELIVERED: ['CONFIRMED', 'DISPUTED'],
  CONFIRMED: ['DISPUTED'],
  CANCELLED: [],
  DISPUTED: ['CONFIRMED', 'CANCELLED'],
};

/**
 * @openapi
 * /collections:
 *   post:
 *     tags: [Collections]
 *     summary: Create a waste collection request linked to a waste listing
 */
router.post('/', authenticate, validate({ body: createCollectionSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const listing = await prisma.wasteListing.findUnique({ where: { id: req.body.listingId } });
    if (!listing || listing.deletedAt) throw new NotFoundError('Waste listing not found');

    // Allow producer, buyer/recycler requesting pickup, or admin
    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const isProducer = listing.producerId === req.user!.id;
    const isReceiverRole = req.user!.roles.some((r) =>
      ([RoleCode.RECYCLER, RoleCode.COMPOST_BIOGAS_PRODUCER, RoleCode.BUYER] as RoleCode[]).includes(r)
    );

    if (!isProducer && !isReceiverRole && !isAdmin) {
      throw new ForbiddenError('Not authorized to request collection for this listing');
    }

    const collection = await prisma.$transaction(async (tx) => {
      const created = await tx.collectionRequest.create({
        data: {
          collectionCode: generateCode('WWC'),
          listingId: listing.id,
          producerId: listing.producerId,
          receiverId: req.body.receiverId ?? (!isProducer ? req.user!.id : null),
          receivingOrganisationId: req.body.receivingOrganisationId ?? null,
          pickupLocationText: req.body.pickupLocationText,
          deliveryLocationText: req.body.deliveryLocationText,
          scheduledDate: req.body.scheduledDate,
          preferredTimeWindow: req.body.preferredTimeWindow,
          estimatedQuantity: req.body.estimatedQuantity,
          unit: req.body.unit,
          specialInstructions: req.body.specialInstructions,
          status: CollectionStatus.REQUESTED,
          statusHistory: {
            create: {
              toStatus: CollectionStatus.REQUESTED,
              changedById: req.user!.id,
              note: 'Collection request created',
            },
          },
        },
        include: {
          listing: { include: { category: true, wasteType: true, images: { take: 1 } } },
          producer: { select: { id: true, fullName: true, phone: true } },
          statusHistory: { orderBy: { createdAt: 'asc' } },
        },
      });

      await tx.wasteListing.update({
        where: { id: listing.id },
        data: { status: ListingStatus.COLLECTION_SCHEDULED },
      });

      return created;
    });

    sendSuccess(res, collection, 'Collection request scheduled', 201);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /collections:
 *   get:
 *     tags: [Collections]
 *     summary: List collections scoped by stakeholder role (or available jobs for collectors)
 */
router.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const status = req.query.status as CollectionStatus | undefined;
    const availableOnly = req.query.available === 'true';

    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const isCollector = req.user!.roles.includes(RoleCode.COLLECTOR);

    let where: Record<string, unknown> = {};
    if (availableOnly && (isCollector || isAdmin)) {
      where = {
        status: CollectionStatus.REQUESTED,
        collectorId: null,
      };
    } else if (!isAdmin) {
      where = {
        OR: [
          { producerId: req.user!.id },
          { collectorId: req.user!.id },
          { receiverId: req.user!.id },
        ],
      };
    }

    if (status && !availableOnly) {
      where = { ...where, status };
    }

    const [items, total] = await Promise.all([
      prisma.collectionRequest.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          listing: { include: { category: true, wasteType: true, images: { take: 1 } } },
          producer: { select: { id: true, fullName: true, phone: true } },
          collector: { select: { id: true, fullName: true, phone: true } },
          receiver: { select: { id: true, fullName: true } },
          receivingOrganisation: { select: { id: true, name: true } },
          statusHistory: { orderBy: { createdAt: 'asc' } },
          weighingRecords: { orderBy: { weighedAt: 'desc' } },
          deliveryRecord: { include: { evidences: true } },
        },
      }),
      prisma.collectionRequest.count({ where }),
    ]);

    sendSuccess(res, items, 'Collections retrieved', 200, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /collections/{id}:
 *   get:
 *     tags: [Collections]
 *     summary: Get full collection details, timeline history, weighing records and delivery record
 */
router.get('/:id', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const col = await prisma.collectionRequest.findUnique({
      where: { id: String(req.params.id) },
      include: {
        listing: { include: { category: true, wasteType: true, images: true } },
        producer: { select: { id: true, fullName: true, phone: true, email: true } },
        collector: { select: { id: true, fullName: true, phone: true } },
        receiver: { select: { id: true, fullName: true, phone: true } },
        receivingOrganisation: true,
        assignments: { orderBy: { assignedAt: 'desc' } },
        statusHistory: {
          orderBy: { createdAt: 'asc' },
          include: { changedBy: { select: { id: true, fullName: true } } },
        },
        weighingRecords: { orderBy: { weighedAt: 'desc' } },
        deliveryRecord: { include: { evidences: true } },
      },
    });
    if (!col) throw new NotFoundError('Collection request not found');

    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const isCollectorViewingOpen =
      req.user!.roles.includes(RoleCode.COLLECTOR) && col.status === CollectionStatus.REQUESTED;
    const isParticipant =
      col.producerId === req.user!.id ||
      col.collectorId === req.user!.id ||
      col.receiverId === req.user!.id;

    if (!isAdmin && !isParticipant && !isCollectorViewingOpen) {
      throw new ForbiddenError('You do not have access to this collection');
    }

    sendSuccess(res, col);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /collections/{id}/assign:
 *   post:
 *     tags: [Collections]
 *     summary: Assign, accept, or reject a collection job
 */
router.post(
  '/:id/assign',
  authenticate,
  authorizeRoles(RoleCode.COLLECTOR, RoleCode.ADMIN),
  validate({ body: assignCollectorSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const col = await prisma.collectionRequest.findUnique({ where: { id: String(req.params.id) } });
      if (!col) throw new NotFoundError('Collection request not found');

      const targetCollectorId =
        req.user!.roles.includes(RoleCode.ADMIN) && req.body.collectorId
          ? req.body.collectorId
          : req.user!.id;

      if (req.body.action === 'REJECT') {
        await prisma.$transaction([
          prisma.collectionAssignment.create({
            data: {
              collectionRequestId: col.id,
              collectorId: targetCollectorId,
              status: 'REJECTED',
              notes: req.body.notes,
              respondedAt: new Date(),
            },
          }),
          ...(col.collectorId === targetCollectorId
            ? [
                prisma.collectionRequest.update({
                  where: { id: col.id },
                  data: { collectorId: null, status: CollectionStatus.REQUESTED },
                }),
              ]
            : []),
        ]);
        return sendSuccess(res, { rejected: true }, 'Collection job rejected');
      }

      const nextStatus =
        req.body.action === 'ACCEPT' ? CollectionStatus.ACCEPTED : CollectionStatus.ASSIGNED;

      const updated = await prisma.$transaction(async (tx) => {
        await tx.collectionAssignment.create({
          data: {
            collectionRequestId: col.id,
            collectorId: targetCollectorId,
            status: req.body.action === 'ACCEPT' ? 'ACCEPTED' : 'OFFERED',
            notes: req.body.notes,
            respondedAt: req.body.action === 'ACCEPT' ? new Date() : null,
          },
        });

        return tx.collectionRequest.update({
          where: { id: col.id },
          data: {
            collectorId: targetCollectorId,
            status: nextStatus,
            statusHistory: {
              create: {
                fromStatus: col.status,
                toStatus: nextStatus,
                changedById: req.user!.id,
                note: req.body.notes || `Collector ${req.body.action.toLowerCase()}ed assignment`,
              },
            },
          },
          include: { statusHistory: { orderBy: { createdAt: 'asc' } }, collector: { select: { id: true, fullName: true } } },
        });
      });

      await createAndDispatchNotification({
        userId: col.producerId,
        type: 'COLLECTION_UPDATE',
        title: 'Collector assigned',
        body: `Your collection ${col.collectionCode} has been ${nextStatus.toLowerCase()}.`,
        entityType: 'collection',
        entityId: col.id,
      });

      sendSuccess(res, updated, 'Collection assignment updated');
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /collections/{id}/status:
 *   patch:
 *     tags: [Collections]
 *     summary: Transition collection status and record status history
 */
router.patch('/:id/status', authenticate, validate({ body: updateStatusSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const col = await prisma.collectionRequest.findUnique({ where: { id: String(req.params.id) } });
    if (!col) throw new NotFoundError('Collection request not found');

    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const isParticipant =
      col.producerId === req.user!.id ||
      col.collectorId === req.user!.id ||
      col.receiverId === req.user!.id;

    if (!isAdmin && !isParticipant) {
      throw new ForbiddenError('Not authorized to update this collection');
    }

    const nextStatus = req.body.status as CollectionStatus;
    if (!isAdmin && !ALLOWED_TRANSITIONS[col.status].includes(nextStatus)) {
      throw new BadRequestError(`Cannot transition collection from ${col.status} to ${nextStatus}`);
    }

    const updated = await prisma.collectionRequest.update({
      where: { id: col.id },
      data: {
        status: nextStatus,
        ...(req.body.etaMinutes !== undefined ? { etaMinutes: req.body.etaMinutes } : {}),
        ...(nextStatus === CollectionStatus.COLLECTED ? { collectedAt: new Date() } : {}),
        ...(nextStatus === CollectionStatus.DELIVERED ? { deliveredAt: new Date() } : {}),
        ...(nextStatus === CollectionStatus.CONFIRMED ? { confirmedAt: new Date() } : {}),
        statusHistory: {
          create: {
            fromStatus: col.status,
            toStatus: nextStatus,
            changedById: req.user!.id,
            note: req.body.note,
            latitude: req.body.latitude,
            longitude: req.body.longitude,
          },
        },
      },
      include: { statusHistory: { orderBy: { createdAt: 'asc' } } },
    });

    await createAndDispatchNotification({
      userId: col.producerId,
      type: 'COLLECTION_UPDATE',
      title: `Collection ${nextStatus.replace(/_/g, ' ')}`,
      body: `Collection ${col.collectionCode} is now ${nextStatus.replace(/_/g, ' ').toLowerCase()}.`,
      entityType: 'collection',
      entityId: col.id,
    });

    sendSuccess(res, updated, 'Collection status updated');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /collections/{id}/weighing:
 *   post:
 *     tags: [Collections]
 *     summary: Record weighing measurement and discrepancy for a collection
 */
router.post(
  '/:id/weighing',
  authenticate,
  authorizeRoles(
    RoleCode.COLLECTOR,
    RoleCode.RECYCLER,
    RoleCode.COMPOST_BIOGAS_PRODUCER,
    RoleCode.ADMIN
  ),
  validate({ body: weighingSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const col = await prisma.collectionRequest.findUnique({ where: { id: String(req.params.id) } });
      if (!col) throw new NotFoundError('Collection request not found');

      const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
      const isAuthorisedForCol =
        isAdmin || col.collectorId === req.user!.id || col.receiverId === req.user!.id;

      if (!isAuthorisedForCol) {
        throw new ForbiddenError('Only the assigned collector, receiver, or admin can record weighing');
      }

      const discrepancyWeight = Math.round((req.body.actualWeight - col.estimatedQuantity) * 100) / 100;

      const result = await prisma.$transaction(async (tx) => {
        const weighing = await tx.weighingRecord.create({
          data: {
            collectionRequestId: col.id,
            stage: req.body.stage,
            estimatedWeight: col.estimatedQuantity,
            actualWeight: req.body.actualWeight,
            unit: req.body.unit,
            discrepancyWeight,
            discrepancyNotes: req.body.discrepancyNotes,
            evidenceImageUrl: req.body.evidenceImageUrl,
            weighedById: req.user!.id,
            isVerified: isAdmin || col.receiverId === req.user!.id,
            verifiedById: isAdmin || col.receiverId === req.user!.id ? req.user!.id : null,
          },
        });

        await tx.collectionRequest.update({
          where: { id: col.id },
          data: {
            actualCollectedQty:
              req.body.stage === 'PICKUP' ? req.body.actualWeight : col.actualCollectedQty,
            deliveredQuantity:
              req.body.stage === 'DELIVERY' ? req.body.actualWeight : col.deliveredQuantity,
            status: req.body.stage === 'PICKUP' ? CollectionStatus.WEIGHED : col.status,
            collectedAt: col.collectedAt ?? new Date(),
            statusHistory: {
              create: {
                fromStatus: col.status,
                toStatus: req.body.stage === 'PICKUP' ? CollectionStatus.WEIGHED : col.status,
                changedById: req.user!.id,
                note: `Weighed at ${req.body.stage}: ${req.body.actualWeight} ${req.body.unit}`,
              },
            },
          },
        });

        return weighing;
      });

      await recordAuditLog({
        actorId: req.user!.id,
        action: 'WEIGHING_RECORDED',
        entityType: 'CollectionRequest',
        entityId: col.id,
        summary: `Stage ${req.body.stage}, actual ${req.body.actualWeight} ${req.body.unit}`,
      });

      sendSuccess(res, result, 'Weighing record saved', 201);
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /collections/{id}/delivery:
 *   post:
 *     tags: [Collections]
 *     summary: Submit delivery record and evidence photos
 */
router.post(
  '/:id/delivery',
  authenticate,
  authorizeRoles(RoleCode.COLLECTOR, RoleCode.ADMIN),
  validate({ body: deliverySchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const col = await prisma.collectionRequest.findUnique({ where: { id: String(req.params.id) } });
      if (!col) throw new NotFoundError('Collection request not found');
      if (col.collectorId !== req.user!.id && !req.user!.roles.includes(RoleCode.ADMIN)) {
        throw new ForbiddenError('Only the assigned collector can record delivery');
      }

      const delivery = await prisma.$transaction(async (tx) => {
        const record = await tx.deliveryRecord.upsert({
          where: { collectionRequestId: col.id },
          update: {
            deliveredQuantity: req.body.deliveredQuantity,
            unit: req.body.unit,
            destinationName: req.body.destinationName,
            recipientName: req.body.recipientName,
            recipientNotes: req.body.recipientNotes,
            deliveredAt: new Date(),
          },
          create: {
            collectionRequestId: col.id,
            deliveredQuantity: req.body.deliveredQuantity,
            unit: req.body.unit,
            destinationName: req.body.destinationName,
            recipientName: req.body.recipientName,
            recipientNotes: req.body.recipientNotes,
            evidences:
              req.body.evidenceUrls && req.body.evidenceUrls.length > 0
                ? {
                    create: req.body.evidenceUrls.map((url: string) => ({
                      imageUrl: url,
                      evidenceType: 'PHOTO',
                    })),
                  }
                : undefined,
          },
          include: { evidences: true },
        });

        await tx.collectionRequest.update({
          where: { id: col.id },
          data: {
            deliveredQuantity: req.body.deliveredQuantity,
            status: CollectionStatus.DELIVERED,
            deliveredAt: new Date(),
            statusHistory: {
              create: {
                fromStatus: col.status,
                toStatus: CollectionStatus.DELIVERED,
                changedById: req.user!.id,
                note: `Delivered ${req.body.deliveredQuantity} ${req.body.unit} to ${req.body.destinationName}`,
              },
            },
          },
        });

        await tx.wasteListing.update({
          where: { id: col.listingId },
          data: { status: ListingStatus.DELIVERED },
        });

        return record;
      });

      sendSuccess(res, delivery, 'Delivery recorded', 201);
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /collections/{id}/confirm-delivery:
 *   post:
 *     tags: [Collections]
 *     summary: Confirm receipt of delivered waste (Receiver, Producer, or Admin)
 */
router.post(
  '/:id/confirm-delivery',
  authenticate,
  validate({ body: confirmDeliverySchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const col = await prisma.collectionRequest.findUnique({
        where: { id: String(req.params.id) },
        include: { deliveryRecord: true },
      });
      if (!col) throw new NotFoundError('Collection request not found');

      const isAllowed =
        col.receiverId === req.user!.id ||
        col.producerId === req.user!.id ||
        req.user!.roles.includes(RoleCode.ADMIN);

      if (!isAllowed) {
        throw new ForbiddenError('Only the receiver, producer, or admin can confirm delivery');
      }

      const confirmedQty =
        req.body.confirmedQuantity ??
        col.deliveryRecord?.deliveredQuantity ??
        col.deliveredQuantity ??
        col.actualCollectedQty ??
        col.estimatedQuantity;

      const updated = await prisma.$transaction(async (tx) => {
        if (col.deliveryRecord) {
          await tx.deliveryRecord.update({
            where: { id: col.deliveryRecord.id },
            data: {
              isConfirmed: true,
              confirmedById: req.user!.id,
              confirmedAt: new Date(),
              deliveredQuantity: confirmedQty,
            },
          });
        } else {
          await tx.deliveryRecord.create({
            data: {
              collectionRequestId: col.id,
              deliveredQuantity: confirmedQty,
              unit: col.unit,
              destinationName: col.deliveryLocationText || 'Verified Receiving Facility',
              confirmedById: req.user!.id,
              isConfirmed: true,
              confirmedAt: new Date(),
            },
          });
        }

        await tx.wasteListing.update({
          where: { id: col.listingId },
          data: { status: ListingStatus.COMPLETED },
        });

        return tx.collectionRequest.update({
          where: { id: col.id },
          data: {
            deliveredQuantity: confirmedQty,
            status: CollectionStatus.CONFIRMED,
            confirmedAt: new Date(),
            statusHistory: {
              create: {
                fromStatus: col.status,
                toStatus: CollectionStatus.CONFIRMED,
                changedById: req.user!.id,
                note: req.body.notes || `Delivery confirmed (${confirmedQty} ${col.unit})`,
              },
            },
          },
          include: { deliveryRecord: true, statusHistory: { orderBy: { createdAt: 'asc' } } },
        });
      });

      sendSuccess(res, updated, 'Delivery confirmed successfully');
    } catch (err) {
      next(err);
    }
  }
);

export default router;
