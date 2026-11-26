import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { ListingStatus, MeasurementUnit, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, optionalAuthenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { memoryUpload } from '../../middleware/upload.middleware';
import { ForbiddenError, NotFoundError, BadRequestError } from '../../shared/errors/AppError';
import { generateCode, parsePagination, sendSuccess } from '../../shared/utils/helpers';
import { uploadMediaBuffer } from '../../shared/utils/storage';
import { matchingService } from '../matching/matching.service';

const router = Router();

const createListingSchema = z.object({
  categoryId: z.string().uuid(),
  wasteTypeId: z.string().uuid(),
  title: z.string().trim().min(3).max(160),
  description: z.string().trim().min(5).max(2000),
  estimatedQuantity: z.coerce.number().positive(),
  unit: z.nativeEnum(MeasurementUnit).default(MeasurementUnit.KG),
  qualityGrade: z.string().trim().max(80).optional(),
  askingPricePerUnit: z.coerce.number().nonnegative().optional(),
  isFreeForRecovery: z.boolean().default(false),
  isNegotiable: z.boolean().default(true),
  currency: z.string().trim().default('XAF'),
  locationName: z.string().trim().min(2).max(200),
  city: z.string().trim().min(2).max(100),
  latitude: z.coerce.number().min(-90).max(90).optional(),
  longitude: z.coerce.number().min(-180).max(180).optional(),
  availableFrom: z.coerce.date().optional(),
  availableUntil: z.coerce.date().optional(),
  status: z.enum([ListingStatus.DRAFT, ListingStatus.AVAILABLE]).default(ListingStatus.AVAILABLE),
  imageUrls: z.array(z.string().min(1)).max(5).optional(),
});

const updateListingSchema = createListingSchema.partial().extend({
  status: z.nativeEnum(ListingStatus).optional(),
});

/**
 * @openapi
 * /waste/categories:
 *   get:
 *     tags: [Waste]
 *     summary: List active waste divisions and categories (with 3-bin mapping)
 *     security: []
 */
router.get('/categories', async (_req: Request, res: Response, next: NextFunction) => {
  try {
    const categories = await prisma.wasteCategory.findMany({
      where: { isActive: true },
      orderBy: { sortOrder: 'asc' },
      include: {
        wasteTypes: {
          where: { isActive: true },
          orderBy: { name: 'asc' },
        },
      },
    });
    sendSuccess(res, categories);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /waste/types:
 *   get:
 *     tags: [Waste]
 *     summary: List waste types optionally filtered by categoryId
 *     security: []
 */
router.get('/types', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const categoryId = req.query.categoryId as string | undefined;
    const types = await prisma.wasteType.findMany({
      where: {
        isActive: true,
        ...(categoryId ? { categoryId } : {}),
      },
      include: { category: { select: { id: true, slug: true, name: true, division: true, sourceBin: true } } },
      orderBy: { name: 'asc' },
    });
    sendSuccess(res, types);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /waste/listings:
 *   post:
 *     tags: [Waste]
 *     summary: Create a new waste listing and trigger supply-demand matching
 */
router.post('/listings', authenticate, validate({ body: createListingSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { imageUrls, ...body } = req.body;

    const category = await prisma.wasteCategory.findUnique({ where: { id: body.categoryId } });
    if (!category) throw new BadRequestError('Invalid waste category');

    const wasteType = await prisma.wasteType.findUnique({ where: { id: body.wasteTypeId } });
    if (!wasteType || wasteType.categoryId !== category.id) {
      throw new BadRequestError('Waste type does not belong to selected category');
    }

    const membership = await prisma.organisationMember.findFirst({
      where: { userId: req.user!.id },
      select: { organisationId: true },
    });

    // Specialised/hazardous waste defaults to pending approval or flagged for authorised handling
    const effectiveStatus =
      category.requiresAuthorised && body.status === ListingStatus.AVAILABLE
        ? ListingStatus.AVAILABLE
        : body.status;

    const listing = await prisma.wasteListing.create({
      data: {
        ...body,
        listingCode: generateCode('WWL'),
        producerId: req.user!.id,
        organisationId: membership?.organisationId ?? null,
        status: effectiveStatus,
        images:
          imageUrls && imageUrls.length > 0
            ? {
                create: imageUrls.map((url: string, index: number) => ({
                  url,
                  isPrimary: index === 0,
                  sortOrder: index,
                })),
              }
            : undefined,
      },
      include: {
        category: true,
        wasteType: true,
        images: true,
        producer: { select: { id: true, fullName: true, producerSubType: true } },
      },
    });

    // Compute deterministic supply-demand matches asynchronously-safe
    if (listing.status === ListingStatus.AVAILABLE) {
      await matchingService.computeMatchesForListing(listing.id);
    }

    sendSuccess(res, listing, 'Waste listing published successfully', 201);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /waste/listings/{id}/images:
 *   post:
 *     tags: [Waste]
 *     summary: Upload photos for a waste listing to cloud storage
 */
router.post(
  '/listings/:id/images',
  authenticate,
  memoryUpload.array('images', 5),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const listing = await prisma.wasteListing.findUnique({ where: { id: String(req.params.id) } });
      if (!listing || listing.deletedAt) throw new NotFoundError('Listing not found');
      if (listing.producerId !== req.user!.id && !req.user!.roles.includes(RoleCode.ADMIN)) {
        throw new ForbiddenError('Only the listing owner can upload images');
      }

      const files = req.files as Express.Multer.File[] | undefined;
      if (!files || files.length === 0) {
        throw new BadRequestError('At least one image file is required');
      }

      const uploaded = await Promise.all(
        files.map((f) => uploadMediaBuffer(f, `wastewise/listings/${listing.id}`))
      );

      const existingCount = await prisma.listingImage.count({ where: { listingId: listing.id } });
      const created = await prisma.$transaction(
        uploaded.map((item, idx) =>
          prisma.listingImage.create({
            data: {
              listingId: listing.id,
              url: item.url,
              publicId: item.publicId,
              isPrimary: existingCount === 0 && idx === 0,
              sortOrder: existingCount + idx,
            },
          })
        )
      );

      sendSuccess(res, created, 'Images uploaded successfully', 201);
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /waste/listings:
 *   get:
 *     tags: [Waste]
 *     summary: List waste listings with pagination, search, category, division, city, and ownership filters
 */
router.get('/listings', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { page, limit, skip } = parsePagination(req.query);
    const search = (req.query.search as string)?.trim();
    const categoryId = req.query.categoryId as string | undefined;
    const categorySlug = req.query.category as string | undefined;
    const city = (req.query.city as string)?.trim();
    const status = req.query.status as ListingStatus | undefined;
    const mine = req.query.mine === 'true';

    const where: Record<string, unknown> = {
      deletedAt: null,
      ...(categoryId ? { categoryId } : {}),
      ...(categorySlug ? { category: { slug: categorySlug } } : {}),
      ...(city ? { city: { contains: city, mode: 'insensitive' } } : {}),
      ...(status ? { status } : !mine ? { status: ListingStatus.AVAILABLE } : {}),
      ...(mine && req.user ? { producerId: req.user.id } : {}),
      ...(search
        ? {
            OR: [
              { title: { contains: search, mode: 'insensitive' } },
              { description: { contains: search, mode: 'insensitive' } },
              { locationName: { contains: search, mode: 'insensitive' } },
              { city: { contains: search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const [items, total] = await Promise.all([
      prisma.wasteListing.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          category: true,
          wasteType: true,
          images: { orderBy: { sortOrder: 'asc' } },
          producer: { select: { id: true, fullName: true, producerSubType: true } },
          _count: { select: { matchingOps: true, materialRequests: true } },
        },
      }),
      prisma.wasteListing.count({ where }),
    ]);

    sendSuccess(res, items, 'Listings retrieved', 200, {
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
 * /waste/listings/{id}:
 *   get:
 *     tags: [Waste]
 *     summary: Get full details of a waste listing
 */
router.get('/listings/:id', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const listing = await prisma.wasteListing.findUnique({
      where: { id: String(req.params.id) },
      include: {
        category: true,
        wasteType: true,
        images: { orderBy: { sortOrder: 'asc' } },
        producer: { select: { id: true, fullName: true, producerSubType: true, phone: true } },
        organisation: { select: { id: true, name: true, verificationStatus: true } },
        matchingOps: {
          orderBy: { score: 'desc' },
          take: 5,
          include: {
            requirement: {
              include: {
                organisation: { select: { id: true, name: true, verificationStatus: true } },
                requester: { select: { id: true, fullName: true } },
              },
            },
          },
        },
      },
    });
    if (!listing || listing.deletedAt) throw new NotFoundError('Waste listing not found');

    await prisma.wasteListing.update({
      where: { id: listing.id },
      data: { viewsCount: { increment: 1 } },
    });

    sendSuccess(res, listing);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /waste/listings/{id}:
 *   patch:
 *     tags: [Waste]
 *     summary: Update a waste listing (owner or admin only)
 */
router.patch('/listings/:id', authenticate, validate({ body: updateListingSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const existing = await prisma.wasteListing.findUnique({ where: { id: String(req.params.id) } });
    if (!existing || existing.deletedAt) throw new NotFoundError('Waste listing not found');
    if (existing.producerId !== req.user!.id && !req.user!.roles.includes(RoleCode.ADMIN)) {
      throw new ForbiddenError('You cannot modify another user\'s listing');
    }

    const { imageUrls: _ignore, ...data } = req.body;
    const updated = await prisma.wasteListing.update({
      where: { id: existing.id },
      data,
      include: { category: true, wasteType: true, images: true },
    });

    if (updated.status === ListingStatus.AVAILABLE) {
      await matchingService.computeMatchesForListing(updated.id);
    }

    sendSuccess(res, updated, 'Listing updated');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /waste/listings/{id}:
 *   delete:
 *     tags: [Waste]
 *     summary: Soft-delete a waste listing (owner or admin only)
 */
router.delete('/listings/:id', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const existing = await prisma.wasteListing.findUnique({ where: { id: String(req.params.id) } });
    if (!existing || existing.deletedAt) throw new NotFoundError('Waste listing not found');
    if (existing.producerId !== req.user!.id && !req.user!.roles.includes(RoleCode.ADMIN)) {
      throw new ForbiddenError('You cannot delete another user\'s listing');
    }

    await prisma.wasteListing.update({
      where: { id: existing.id },
      data: { deletedAt: new Date(), status: ListingStatus.CANCELLED },
    });

    sendSuccess(res, { deleted: true }, 'Listing cancelled and removed');
  } catch (err) {
    next(err);
  }
});

export default router;
