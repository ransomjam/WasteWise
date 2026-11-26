import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { prisma } from '../../config/prisma';
import { authenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { NotFoundError, ForbiddenError } from '../../shared/errors/AppError';
import { sendSuccess } from '../../shared/utils/helpers';
import { RoleCode } from '@prisma/client';

const router = Router();

const updateProfileSchema = z.object({
  fullName: z.string().trim().min(2).max(120).optional(),
  phone: z.string().trim().min(6).max(25).optional(),
  bio: z.string().trim().max(500).optional(),
  producerSubType: z.string().trim().max(60).optional(),
  avatarUrl: z.string().url().optional(),
  preferredCurrency: z.string().trim().min(3).max(5).optional(),
  preferredLanguage: z.string().trim().min(2).max(10).optional(),
});

const addressSchema = z.object({
  label: z.string().trim().min(1).max(60).default('Primary'),
  streetLine: z.string().trim().min(2).max(200),
  neighbourhood: z.string().trim().max(100).optional(),
  city: z.string().trim().min(2).max(100),
  region: z.string().trim().max(100).optional(),
  country: z.string().trim().default('Cameroon'),
  latitude: z.number().min(-90).max(90).optional(),
  longitude: z.number().min(-180).max(180).optional(),
  isDefault: z.boolean().default(false),
});

/**
 * @openapi
 * /users/me:
 *   get:
 *     tags: [Users]
 *     summary: Get full profile of authenticated user including addresses and organisations
 */
router.get('/me', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const user = await prisma.user.findUniqueOrThrow({
      where: { id: req.user!.id },
      select: {
        id: true,
        email: true,
        phone: true,
        fullName: true,
        avatarUrl: true,
        bio: true,
        producerSubType: true,
        status: true,
        emailVerified: true,
        phoneVerified: true,
        preferredCurrency: true,
        preferredLanguage: true,
        createdAt: true,
        userRoles: { include: { role: true } },
        addresses: true,
        organisationMemberships: { include: { organisation: true } },
      },
    });
    sendSuccess(res, {
      ...user,
      roles: user.userRoles.map((ur) => ur.role.code),
      primaryRole: user.userRoles.find((ur) => ur.isPrimary)?.role.code ?? user.userRoles[0]?.role.code,
    });
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /users/me:
 *   patch:
 *     tags: [Users]
 *     summary: Update authenticated user's profile
 */
router.patch('/me', authenticate, validate({ body: updateProfileSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const updated = await prisma.user.update({
      where: { id: req.user!.id },
      data: req.body,
      select: {
        id: true,
        email: true,
        phone: true,
        fullName: true,
        avatarUrl: true,
        bio: true,
        producerSubType: true,
        preferredCurrency: true,
        preferredLanguage: true,
        updatedAt: true,
      },
    });
    sendSuccess(res, updated, 'Profile updated');
  } catch (err) {
    next(err);
  }
});

router.post('/me/addresses', authenticate, validate({ body: addressSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    if (req.body.isDefault) {
      await prisma.address.updateMany({ where: { userId: req.user!.id }, data: { isDefault: false } });
    }
    const address = await prisma.address.create({
      data: { ...req.body, userId: req.user!.id },
    });
    sendSuccess(res, address, 'Address saved', 201);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /users/{id}:
 *   get:
 *     tags: [Users]
 *     summary: View public profile of a stakeholder
 */
router.get('/:id', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const targetId = String(req.params.id);
    const isSelfOrAdmin = targetId === req.user!.id || req.user!.roles.includes(RoleCode.ADMIN);

    const user = await prisma.user.findUnique({
      where: { id: targetId },
      select: {
        id: true,
        fullName: true,
        avatarUrl: true,
        bio: true,
        producerSubType: true,
        status: true,
        email: isSelfOrAdmin,
        phone: isSelfOrAdmin,
        userRoles: { include: { role: { select: { code: true, name: true } } } },
        organisationMemberships: {
          include: {
            organisation: {
              select: { id: true, name: true, type: true, verificationStatus: true },
            },
          },
        },
        createdAt: true,
      },
    });

    if (!user) throw new NotFoundError('User not found');
    sendSuccess(res, user);
  } catch (err) {
    next(err);
  }
});

export default router;
