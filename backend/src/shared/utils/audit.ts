import { prisma } from '../../config/prisma';
import { logger } from '../../config/logger';

export async function recordAuditLog(params: {
  actorId?: string | null;
  action: string;
  entityType: string;
  entityId?: string | null;
  ipAddress?: string | null;
  userAgent?: string | null;
  summary?: string;
}) {
  try {
    await prisma.auditLog.create({
      data: {
        actorId: params.actorId ?? null,
        action: params.action,
        entityType: params.entityType,
        entityId: params.entityId ?? null,
        ipAddress: params.ipAddress ?? null,
        userAgent: params.userAgent ?? null,
        summary: params.summary ?? null,
      },
    });
  } catch (err) {
    logger.warn({ err, params }, 'Failed to write audit log');
  }
}
