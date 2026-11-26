import { Router, Request, Response, NextFunction } from 'express';
import { CollectionStatus, ListingStatus, PaymentStatus, ProcessingStatus, RecoveryMethod, WasteDivision } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, optionalAuthenticate } from '../../middleware/auth.middleware';
import { sendSuccess, toKg } from '../../shared/utils/helpers';

const router = Router();

/**
 * Compute platform environmental impact strictly from verified records without double-counting:
 * - Collected weight comes from confirmed/collected/delivered CollectionRequest actual weights.
 * - Processed / recovered weight is derived separately from COMPLETED ResourceRecoveryRecords
 *   grouped by RecoveryMethod (RECYCLING/REUSE vs COMPOSTING/BIOGAS vs AUTHORISED_DISPOSAL).
 */
export async function computePlatformImpact(period: string = 'year') {
  const now = new Date();
  let startDate: Date | undefined;
  if (period === 'month') {
    startDate = new Date(now.getFullYear(), now.getMonth(), 1);
  } else if (period === 'year') {
    startDate = new Date(now.getFullYear(), 0, 1);
  }

  const dateFilter = startDate ? { gte: startDate } : undefined;

  const [
    verifiedCollections,
    recoveryRecords,
    activeParticipants,
    participatingOrgs,
    confirmedTx,
  ] = await Promise.all([
    prisma.collectionRequest.findMany({
      where: {
        status: {
          in: [
            CollectionStatus.COLLECTED,
            CollectionStatus.WEIGHED,
            CollectionStatus.IN_TRANSIT,
            CollectionStatus.DELIVERED,
            CollectionStatus.CONFIRMED,
          ],
        },
        ...(dateFilter ? { createdAt: dateFilter } : {}),
      },
      include: { listing: { include: { category: true } } },
    }),
    prisma.resourceRecoveryRecord.findMany({
      where: {
        processingStatus: ProcessingStatus.COMPLETED,
        ...(dateFilter ? { recoveryDate: dateFilter } : {}),
      },
      include: { category: true },
      orderBy: { recoveryDate: 'asc' },
    }),
    prisma.user.count({ where: { deletedAt: null, status: 'ACTIVE' } }),
    prisma.organisation.count({ where: { deletedAt: null } }),
    prisma.transaction.aggregate({
      where: {
        paymentStatus: PaymentStatus.CONFIRMED,
        ...(dateFilter ? { createdAt: dateFilter } : {}),
      },
      _sum: { totalAmount: true },
      _count: true,
    }),
  ]);

  // Distinct stage quantities (never summed across stages as separate waste)
  let totalCollectedFromCollectionsKg = 0;
  let totalDeliveredKg = 0;
  for (const col of verifiedCollections) {
    if (col.actualCollectedQty != null) {
      totalCollectedFromCollectionsKg += toKg(col.actualCollectedQty, col.unit);
    }
    if (col.deliveredQuantity != null) {
      totalDeliveredKg += toKg(col.deliveredQuantity, col.unit);
    }
  }

  let materialsRecycledKg = 0;
  let organicRecoveredKg = 0;
  let residualDisposedKg = 0;
  let totalProcessedInputKg = 0;

  const monthlyMap = new Map<string, number>();
  const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  for (const rec of recoveryRecords) {
    totalProcessedInputKg += rec.inputQuantityKg;
    if (
      rec.recoveryMethod === RecoveryMethod.RECYCLING ||
      rec.recoveryMethod === RecoveryMethod.REUSE ||
      rec.recoveryMethod === RecoveryMethod.REFURBISHMENT
    ) {
      materialsRecycledKg += rec.inputQuantityKg;
    } else if (
      rec.recoveryMethod === RecoveryMethod.COMPOSTING ||
      rec.recoveryMethod === RecoveryMethod.BIOGAS_PRODUCTION
    ) {
      organicRecoveredKg += rec.inputQuantityKg;
    } else if (rec.recoveryMethod === RecoveryMethod.AUTHORISED_DISPOSAL) {
      residualDisposedKg += rec.inputQuantityKg;
    }

    const d = new Date(rec.recoveryDate);
    const label = monthNames[d.getMonth()];
    monthlyMap.set(label, (monthlyMap.get(label) ?? 0) + rec.outputQuantityKg / 1000);
  }

  // Total waste handled = max of verified collected or verified processed input to strictly avoid double counting
  // collections that are also linked to a ResourceRecoveryRecord
  const linkedCollectionIds = new Set(
    recoveryRecords.map((r) => r.collectionRequestId).filter(Boolean)
  );
  const unlinkedCollectedKg = verifiedCollections
    .filter((c) => !linkedCollectionIds.has(c.id))
    .reduce((acc, c) => acc + toKg(c.actualCollectedQty ?? 0, c.unit), 0);

  const totalWasteCollectedKg = totalProcessedInputKg + unlinkedCollectedKg;

  const monthlyTrend = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'].map((m) => ({
    month: m,
    tonnes: Math.round((monthlyMap.get(m) ?? 0) * 100) / 100,
  }));

  return {
    period,
    quantities: {
      totalWasteCollectedKg: Math.round(totalWasteCollectedKg * 10) / 10,
      totalWasteCollectedTonnes: Math.round((totalWasteCollectedKg / 1000) * 10) / 10,
      totalDeliveredKg: Math.round(totalDeliveredKg * 10) / 10,
      totalProcessedInputKg: Math.round(totalProcessedInputKg * 10) / 10,
      materialsRecycledKg: Math.round(materialsRecycledKg * 10) / 10,
      materialsRecycledTonnes: Math.round((materialsRecycledKg / 1000) * 10) / 10,
      organicRecoveredKg: Math.round(organicRecoveredKg * 10) / 10,
      organicRecoveredTonnes: Math.round((organicRecoveredKg / 1000) * 10) / 10,
      residualDisposedKg: Math.round(residualDisposedKg * 10) / 10,
      residualDisposedTonnes: Math.round((residualDisposedKg / 1000) * 10) / 10,
    },
    counts: {
      totalDeliveries: verifiedCollections.filter(
        (c) => c.status === CollectionStatus.DELIVERED || c.status === CollectionStatus.CONFIRMED
      ).length,
      activeParticipants,
      participatingOrganisations: participatingOrgs,
      confirmedTransactions: confirmedTx._count,
    },
    financial: {
      totalTransactionValue: confirmedTx._sum.totalAmount ?? 0,
      currency: 'XAF',
    },
    monthlyTrend,
  };
}

/**
 * @openapi
 * /analytics/dashboard:
 *   get:
 *     tags: [Analytics]
 *     summary: Role-tailored dashboard metrics, active listings, collections, and matching opportunities
 */
router.get('/dashboard', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = req.user!.id;

    const [
      activeListingsCount,
      pendingCollectionsCount,
      completedCollections,
      availableJobsCount,
      matchingOpportunities,
      recentCollections,
      earningsAgg,
      unreadNotifications,
    ] = await Promise.all([
      prisma.wasteListing.count({
        where: { producerId: userId, deletedAt: null, status: ListingStatus.AVAILABLE },
      }),
      prisma.collectionRequest.count({
        where: {
          OR: [{ producerId: userId }, { collectorId: userId }, { receiverId: userId }],
          status: {
            in: [
              CollectionStatus.REQUESTED,
              CollectionStatus.ASSIGNED,
              CollectionStatus.ACCEPTED,
              CollectionStatus.SCHEDULED,
              CollectionStatus.IN_PROGRESS,
              CollectionStatus.IN_TRANSIT,
            ],
          },
        },
      }),
      prisma.collectionRequest.findMany({
        where: {
          OR: [{ producerId: userId }, { collectorId: userId }, { receiverId: userId }],
          status: { in: [CollectionStatus.DELIVERED, CollectionStatus.CONFIRMED] },
        },
        select: { deliveredQuantity: true, actualCollectedQty: true, unit: true },
      }),
      prisma.collectionRequest.count({
        where: { status: CollectionStatus.REQUESTED, collectorId: null },
      }),
      prisma.matchingOpportunity.findMany({
        where: {
          OR: [{ listing: { producerId: userId } }, { requirement: { requesterId: userId } }],
        },
        orderBy: { score: 'desc' },
        take: 5,
        include: {
          listing: { select: { id: true, title: true, estimatedQuantity: true, unit: true, city: true } },
          requirement: {
            select: {
              id: true,
              title: true,
              offeredPricePerUnit: true,
              organisation: { select: { name: true } },
            },
          },
        },
      }),
      prisma.collectionRequest.findMany({
        where: { OR: [{ producerId: userId }, { collectorId: userId }, { receiverId: userId }] },
        orderBy: { updatedAt: 'desc' },
        take: 5,
        include: {
          listing: { select: { id: true, title: true } },
          collector: { select: { id: true, fullName: true } },
        },
      }),
      prisma.transaction.aggregate({
        where: {
          OR: [{ sellerId: userId }, { collectorId: userId }],
          paymentStatus: PaymentStatus.CONFIRMED,
        },
        _sum: { materialSubtotal: true, collectionFee: true, transportFee: true },
      }),
      prisma.notification.count({ where: { userId, isRead: false } }),
    ]);

    const userWasteRecoveredKg = completedCollections.reduce(
      (sum, c) => sum + toKg(c.deliveredQuantity ?? c.actualCollectedQty ?? 0, c.unit),
      0
    );

    const totalEarnings =
      (earningsAgg._sum.materialSubtotal ?? 0) +
      (earningsAgg._sum.collectionFee ?? 0) +
      (earningsAgg._sum.transportFee ?? 0);

    sendSuccess(res, {
      roles: req.user!.roles,
      metrics: {
        activeListings: activeListingsCount,
        pendingCollections: pendingCollectionsCount,
        completedCollections: completedCollections.length,
        availableCollectorJobs: availableJobsCount,
        wasteRecoveredKg: Math.round(userWasteRecoveredKg * 10) / 10,
        totalEarnings,
        currency: 'XAF',
        unreadNotifications,
      },
      matchingOpportunities,
      recentCollections,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /analytics/impact:
 *   get:
 *     tags: [Analytics]
 *     summary: Verified platform-wide environmental impact metrics and recovery trends
 */
router.get('/impact', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const period = (req.query.period as string) || 'year';
    const impact = await computePlatformImpact(period);
    sendSuccess(res, impact);
  } catch (err) {
    next(err);
  }
});

export default router;
