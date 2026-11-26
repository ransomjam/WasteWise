import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { MeasurementUnit, PaymentMethod, PaymentStatus, RoleCode, TransactionStatus } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { ForbiddenError, NotFoundError } from '../../shared/errors/AppError';
import { generateCode, parsePagination, sendSuccess } from '../../shared/utils/helpers';
import { createAndDispatchNotification } from '../../shared/utils/notifier';
import { recordAuditLog } from '../../shared/utils/audit';

// Payment provider abstraction interface so external gateways (Stripe / Mobile Money / Paystack) plug in cleanly
export interface PaymentProviderAdapter {
  readonly providerName: string;
  initiatePayment(params: {
    amount: number;
    currency: string;
    reference: string;
  }): Promise<{ externalRef: string; status: PaymentStatus }>;
}

class ManualPaymentAdapter implements PaymentProviderAdapter {
  readonly providerName = 'MANUAL';
  async initiatePayment(params: { amount: number; currency: string; reference: string }) {
    // Never pretend payment completed automatically — explicitly mark AWAITING_CONFIRMATION
    return {
      externalRef: `MAN-${params.reference}`,
      status: PaymentStatus.AWAITING_CONFIRMATION,
    };
  }
}

const paymentAdapter: PaymentProviderAdapter = new ManualPaymentAdapter();

const router = Router();

const createTransactionSchema = z.object({
  listingId: z.string().uuid().optional(),
  collectionRequestId: z.string().uuid().optional(),
  sellerId: z.string().uuid(),
  buyerId: z.string().uuid().optional(),
  collectorId: z.string().uuid().optional(),
  collectionFee: z.coerce.number().nonnegative().default(0),
  transportFee: z.coerce.number().nonnegative().default(0),
  currency: z.string().default('XAF'),
  paymentMethod: z.nativeEnum(PaymentMethod).default(PaymentMethod.MANUAL_CONFIRMATION),
  notes: z.string().trim().max(500).optional(),
  items: z
    .array(
      z.object({
        description: z.string().trim().min(2).max(200),
        quantity: z.coerce.number().positive(),
        unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
        unitPrice: z.coerce.number().nonnegative(),
      })
    )
    .min(1),
});

const confirmPaymentSchema = z.object({
  externalRef: z.string().trim().max(120).optional(),
  notes: z.string().trim().max(500).optional(),
});

/**
 * @openapi
 * /transactions:
 *   post:
 *     tags: [Transactions]
 *     summary: Create a commercial transaction with itemized totals and pending payment record
 */
router.post('/', authenticate, validate({ body: createTransactionSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const buyerId = req.body.buyerId ?? req.user!.id;
    const computedItems = req.body.items.map(
      (item: { description: string; quantity: number; unit: MeasurementUnit; unitPrice: number }) => ({
        ...item,
        lineTotal: Math.round(item.quantity * item.unitPrice * 100) / 100,
      })
    );

    const materialSubtotal = computedItems.reduce((sum: number, i: { lineTotal: number }) => sum + i.lineTotal, 0);
    const totalAmount =
      Math.round((materialSubtotal + req.body.collectionFee + req.body.transportFee) * 100) / 100;

    const txCode = generateCode('WWT');
    const receiptNumber = generateCode('RCP');

    const gatewayResult = await paymentAdapter.initiatePayment({
      amount: totalAmount,
      currency: req.body.currency,
      reference: txCode,
    });

    const transaction = await prisma.transaction.create({
      data: {
        transactionCode: txCode,
        listingId: req.body.listingId,
        collectionRequestId: req.body.collectionRequestId,
        sellerId: req.body.sellerId,
        buyerId,
        collectorId: req.body.collectorId,
        materialSubtotal,
        collectionFee: req.body.collectionFee,
        transportFee: req.body.transportFee,
        totalAmount,
        currency: req.body.currency,
        status: TransactionStatus.PENDING,
        paymentStatus: gatewayResult.status,
        notes: req.body.notes,
        items: { create: computedItems },
        payments: {
          create: {
            amount: totalAmount,
            currency: req.body.currency,
            provider: paymentAdapter.providerName,
            method: req.body.paymentMethod,
            status: gatewayResult.status,
            externalRef: gatewayResult.externalRef,
            receiptNumber,
          },
        },
      },
      include: {
        items: true,
        payments: true,
        seller: { select: { id: true, fullName: true } },
        buyer: { select: { id: true, fullName: true } },
      },
    });

    await createAndDispatchNotification({
      userId: req.body.sellerId,
      type: 'PAYMENT_UPDATE',
      title: 'New transaction initiated',
      body: `Transaction ${txCode} for ${req.body.currency} ${totalAmount.toLocaleString()} is awaiting payment confirmation.`,
      entityType: 'transaction',
      entityId: transaction.id,
    });

    sendSuccess(res, transaction, 'Transaction created (awaiting payment confirmation)', 201);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /transactions:
 *   get:
 *     tags: [Transactions]
 *     summary: List transactions for authenticated stakeholder
 */
router.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);

    const where = isAdmin
      ? {}
      : {
          OR: [
            { sellerId: req.user!.id },
            { buyerId: req.user!.id },
            { collectorId: req.user!.id },
          ],
        };

    const [items, total] = await Promise.all([
      prisma.transaction.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          items: true,
          payments: true,
          seller: { select: { id: true, fullName: true } },
          buyer: { select: { id: true, fullName: true } },
          collector: { select: { id: true, fullName: true } },
          listing: { select: { id: true, title: true, listingCode: true } },
        },
      }),
      prisma.transaction.count({ where }),
    ]);

    sendSuccess(res, items, 'Transactions retrieved', 200, {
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
    const tx = await prisma.transaction.findUnique({
      where: { id: String(req.params.id) },
      include: {
        items: true,
        payments: true,
        seller: { select: { id: true, fullName: true, email: true } },
        buyer: { select: { id: true, fullName: true, email: true } },
        collector: { select: { id: true, fullName: true } },
        listing: true,
        collectionRequest: true,
      },
    });
    if (!tx) throw new NotFoundError('Transaction not found');

    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    const isParty =
      tx.sellerId === req.user!.id || tx.buyerId === req.user!.id || tx.collectorId === req.user!.id;
    if (!isAdmin && !isParty) throw new ForbiddenError('Access denied to transaction');

    sendSuccess(res, tx);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /transactions/{id}/confirm-payment:
 *   post:
 *     tags: [Transactions]
 *     summary: Manually confirm receipt of payment (Seller or Admin)
 */
router.post(
  '/:id/confirm-payment',
  authenticate,
  validate({ body: confirmPaymentSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const tx = await prisma.transaction.findUnique({
        where: { id: String(req.params.id) },
        include: { payments: true },
      });
      if (!tx) throw new NotFoundError('Transaction not found');

      const canConfirm = tx.sellerId === req.user!.id || req.user!.roles.includes(RoleCode.ADMIN);
      if (!canConfirm) {
        throw new ForbiddenError('Only the seller or an administrator can confirm payment receipt');
      }

      const updated = await prisma.$transaction(async (db) => {
        const latestPayment = tx.payments[0];
        if (latestPayment) {
          await db.paymentRecord.update({
            where: { id: latestPayment.id },
            data: {
              status: PaymentStatus.CONFIRMED,
              externalRef: req.body.externalRef ?? latestPayment.externalRef,
              notes: req.body.notes,
              confirmedById: req.user!.id,
              confirmedAt: new Date(),
            },
          });
        }
        return db.transaction.update({
          where: { id: tx.id },
          data: {
            status: TransactionStatus.COMPLETED,
            paymentStatus: PaymentStatus.CONFIRMED,
            completedAt: new Date(),
          },
          include: { items: true, payments: true },
        });
      });

      await recordAuditLog({
        actorId: req.user!.id,
        action: 'PAYMENT_CONFIRMED',
        entityType: 'Transaction',
        entityId: tx.id,
        summary: `Payment confirmed for ${tx.transactionCode}`,
      });

      sendSuccess(res, updated, 'Payment confirmed');
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /transactions/{id}/receipt:
 *   get:
 *     tags: [Transactions]
 *     summary: Generate structured receipt for a transaction
 */
router.get('/:id/receipt', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const tx = await prisma.transaction.findUnique({
      where: { id: String(req.params.id) },
      include: {
        items: true,
        payments: true,
        seller: { select: { fullName: true, email: true } },
        buyer: { select: { fullName: true, email: true } },
        collector: { select: { fullName: true } },
      },
    });
    if (!tx) throw new NotFoundError('Transaction not found');

    const isAdmin = req.user!.roles.includes(RoleCode.ADMIN);
    if (!isAdmin && tx.sellerId !== req.user!.id && tx.buyerId !== req.user!.id && tx.collectorId !== req.user!.id) {
      throw new ForbiddenError('Not authorized to view this receipt');
    }

    const primaryPayment = tx.payments[0];
    sendSuccess(res, {
      receiptNumber: primaryPayment?.receiptNumber ?? `RCP-${tx.transactionCode}`,
      transactionCode: tx.transactionCode,
      issuedAt: tx.completedAt ?? tx.createdAt,
      status: tx.status,
      paymentStatus: tx.paymentStatus,
      paymentMethod: primaryPayment?.method ?? 'MANUAL_CONFIRMATION',
      currency: tx.currency,
      seller: tx.seller,
      buyer: tx.buyer,
      collector: tx.collector,
      items: tx.items,
      breakdown: {
        materialSubtotal: tx.materialSubtotal,
        collectionFee: tx.collectionFee,
        transportFee: tx.transportFee,
        platformFee: tx.platformFee,
        totalAmount: tx.totalAmount,
      },
    });
  } catch (err) {
    next(err);
  }
});

export default router;
