import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { prisma } from '../../config/prisma';
import { authenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { ForbiddenError, NotFoundError } from '../../shared/errors/AppError';
import { sendSuccess } from '../../shared/utils/helpers';

const router = Router();

const deviceTokenSchema = z.object({
  token: z.string().trim().min(10),
  platform: z.enum(['android', 'ios', 'web']),
});

/**
 * @openapi
 * /notifications:
 *   get:
 *     tags: [Notifications]
 *     summary: List notifications for the authenticated user
 */
router.get('/', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const items = await prisma.notification.findMany({
      where: { userId: req.user!.id },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
    const unreadCount = items.filter((n) => !n.isRead).length;
    sendSuccess(res, { items, unreadCount });
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /notifications/{id}/read:
 *   patch:
 *     tags: [Notifications]
 *     summary: Mark a notification as read
 */
router.patch('/:id/read', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const notif = await prisma.notification.findUnique({ where: { id: String(req.params.id) } });
    if (!notif) throw new NotFoundError('Notification not found');
    if (notif.userId !== req.user!.id) throw new ForbiddenError('Access denied');

    const updated = await prisma.notification.update({
      where: { id: notif.id },
      data: { isRead: true, readAt: new Date() },
    });
    sendSuccess(res, updated, 'Notification marked as read');
  } catch (err) {
    next(err);
  }
});

router.patch('/read-all', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    await prisma.notification.updateMany({
      where: { userId: req.user!.id, isRead: false },
      data: { isRead: true, readAt: new Date() },
    });
    sendSuccess(res, { readAll: true });
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /notifications/device-token:
 *   post:
 *     tags: [Notifications]
 *     summary: Register FCM device token for push notifications
 */
router.post('/device-token', authenticate, validate({ body: deviceTokenSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const record = await prisma.deviceToken.upsert({
      where: { token: req.body.token },
      update: { userId: req.user!.id, platform: req.body.platform, isActive: true },
      create: { userId: req.user!.id, token: req.body.token, platform: req.body.platform },
    });
    sendSuccess(res, record, 'Device token registered', 201);
  } catch (err) {
    next(err);
  }
});

export default router;
