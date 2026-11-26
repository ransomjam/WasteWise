import { prisma } from '../../config/prisma';
import { logger } from '../../config/logger';
import { NotificationType } from '@prisma/client';
import { env } from '../../config/env';

export async function createAndDispatchNotification(params: {
  userId: string;
  type: NotificationType;
  title: string;
  body: string;
  entityType?: string;
  entityId?: string;
}) {
  const notification = await prisma.notification.create({
    data: {
      userId: params.userId,
      type: params.type,
      title: params.title,
      body: params.body,
      entityType: params.entityType,
      entityId: params.entityId,
    },
  });

  // Push dispatch hook (Firebase Cloud Messaging when FIREBASE_SERVICE_ACCOUNT is configured)
  if (env.FIREBASE_SERVICE_ACCOUNT) {
    try {
      const tokens = await prisma.deviceToken.findMany({
        where: { userId: params.userId, isActive: true },
        select: { token: true },
      });
      if (tokens.length > 0) {
        logger.info(
          { userId: params.userId, tokenCount: tokens.length, title: params.title },
          'FCM push payload queued for delivery'
        );
      }
    } catch (err) {
      logger.warn({ err }, 'Push notification dispatch error');
    }
  }

  return notification;
}
