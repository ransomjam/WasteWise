import { Router, Request, Response, NextFunction } from 'express';
import { ListingStatus, RequirementStatus } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { optionalAuthenticate } from '../../middleware/auth.middleware';
import { parsePagination, sendSuccess } from '../../shared/utils/helpers';

const router = Router();

/**
 * @openapi
 * /marketplace:
 *   get:
 *     tags: [Marketplace]
 *     summary: Combined marketplace overview of available waste and active material needs
 */
router.get('/', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const search = (req.query.search as string)?.trim();
    const categorySlug = req.query.category as string | undefined;

    const [availableWaste, materialNeeds, categories] = await Promise.all([
      prisma.wasteListing.findMany({
        where: {
          deletedAt: null,
          status: ListingStatus.AVAILABLE,
          ...(categorySlug ? { category: { slug: categorySlug } } : {}),
          ...(search
            ? {
                OR: [
                  { title: { contains: search, mode: 'insensitive' } },
                  { city: { contains: search, mode: 'insensitive' } },
                  { locationName: { contains: search, mode: 'insensitive' } },
                ],
              }
            : {}),
        },
        orderBy: { createdAt: 'desc' },
        take: 20,
        include: {
          category: true,
          wasteType: true,
          images: { orderBy: { sortOrder: 'asc' } },
          producer: { select: { id: true, fullName: true, producerSubType: true } },
        },
      }),
      prisma.materialRequirement.findMany({
        where: {
          deletedAt: null,
          status: RequirementStatus.ACTIVE,
          ...(categorySlug ? { category: { slug: categorySlug } } : {}),
          ...(search
            ? {
                OR: [
                  { title: { contains: search, mode: 'insensitive' } },
                  { preferredCity: { contains: search, mode: 'insensitive' } },
                ],
              }
            : {}),
        },
        orderBy: { createdAt: 'desc' },
        take: 20,
        include: {
          category: true,
          wasteType: true,
          organisation: { select: { id: true, name: true, verificationStatus: true, type: true } },
          requester: { select: { id: true, fullName: true } },
        },
      }),
      prisma.wasteCategory.findMany({ where: { isActive: true }, orderBy: { sortOrder: 'asc' } }),
    ]);

    sendSuccess(res, { availableWaste, materialNeeds, categories });
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /marketplace/available-waste:
 *   get:
 *     tags: [Marketplace]
 *     summary: Paginated available waste listings for buyers, recyclers, and compost producers
 */
router.get('/available-waste', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const search = (req.query.search as string)?.trim();
    const category = req.query.category as string | undefined;
    const division = req.query.division as string | undefined;
    const city = (req.query.city as string)?.trim();
    const sortBy = (req.query.sortBy as string) || 'newest';

    const where: Record<string, unknown> = {
      deletedAt: null,
      status: ListingStatus.AVAILABLE,
      ...(category ? { category: { slug: category } } : {}),
      ...(division ? { category: { division } } : {}),
      ...(city ? { city: { contains: city, mode: 'insensitive' } } : {}),
      ...(search
        ? {
            OR: [
              { title: { contains: search, mode: 'insensitive' } },
              { description: { contains: search, mode: 'insensitive' } },
              { city: { contains: search, mode: 'insensitive' } },
              { locationName: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const orderBy =
      sortBy === 'price_asc'
        ? { askingPricePerUnit: 'asc' as const }
        : sortBy === 'price_desc'
          ? { askingPricePerUnit: 'desc' as const }
          : sortBy === 'quantity_desc'
            ? { estimatedQuantity: 'desc' as const }
            : { createdAt: 'desc' as const };

    const [items, total] = await Promise.all([
      prisma.wasteListing.findMany({
        where,
        skip,
        take: limit,
        orderBy,
        include: {
          category: true,
          wasteType: true,
          images: { orderBy: { sortOrder: 'asc' } },
          producer: { select: { id: true, fullName: true, producerSubType: true } },
        },
      }),
      prisma.wasteListing.count({ where }),
    ]);

    sendSuccess(res, items, 'Available waste retrieved', 200, {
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
 * /marketplace/material-needs:
 *   get:
 *     tags: [Marketplace]
 *     summary: Paginated active material requirements from recyclers, composters, and buyers
 */
router.get('/material-needs', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const search = (req.query.search as string)?.trim();
    const category = req.query.category as string | undefined;
    const city = (req.query.city as string)?.trim();

    const where: Record<string, unknown> = {
      deletedAt: null,
      status: RequirementStatus.ACTIVE,
      ...(category ? { category: { slug: category } } : {}),
      ...(city ? { preferredCity: { contains: city, mode: 'insensitive' } } : {}),
      ...(search
        ? {
            OR: [
              { title: { contains: search, mode: 'insensitive' } },
              { description: { contains: search, mode: 'insensitive' } },
              { preferredCity: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const [items, total] = await Promise.all([
      prisma.materialRequirement.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          category: true,
          wasteType: true,
          organisation: { select: { id: true, name: true, verificationStatus: true, type: true } },
          requester: { select: { id: true, fullName: true } },
        },
      }),
      prisma.materialRequirement.count({ where }),
    ]);

    sendSuccess(res, items, 'Material needs retrieved', 200, {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
    });
  } catch (err) {
    next(err);
  }
});

export default router;
