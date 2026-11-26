import { Router, Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { ArticleCategory, CampaignStatus, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { authenticate, authorizeRoles, optionalAuthenticate } from '../../middleware/auth.middleware';
import { validate } from '../../middleware/validate.middleware';
import { ConflictError, NotFoundError } from '../../shared/errors/AppError';
import { sendSuccess } from '../../shared/utils/helpers';

export const educationRouter = Router();
export const campaignsRouter = Router();

const createArticleSchema = z.object({
  slug: z.string().trim().min(3).max(120),
  title: z.string().trim().min(3).max(200),
  summary: z.string().trim().min(10).max(500),
  content: z.string().trim().min(20),
  category: z.nativeEnum(ArticleCategory),
  coverImageUrl: z.string().optional(),
  readTimeMinutes: z.coerce.number().int().positive().default(4),
  isFeatured: z.boolean().default(false),
});

/**
 * @openapi
 * /education/articles:
 *   get:
 *     tags: [Education]
 *     summary: List published environmental education articles
 *     security: []
 */
educationRouter.get('/articles', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const category = req.query.category as ArticleCategory | undefined;
    const search = (req.query.search as string)?.trim();

    const articles = await prisma.educationalArticle.findMany({
      where: {
        isPublished: true,
        ...(category ? { category } : {}),
        ...(search
          ? {
              OR: [
                { title: { contains: search, mode: 'insensitive' } },
                { summary: { contains: search, mode: 'insensitive' } },
              ],
            }
          : {}),
      },
      orderBy: [{ isFeatured: 'desc' }, { publishedAt: 'desc' }],
    });
    sendSuccess(res, articles);
  } catch (err) {
    next(err);
  }
});

educationRouter.get('/articles/:id', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const idOrSlug = String(req.params.id);
    const isUuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(idOrSlug);
    const article = await prisma.educationalArticle.findFirst({
      where: isUuid ? { id: idOrSlug } : { slug: idOrSlug },
      include: { author: { select: { id: true, fullName: true } } },
    });
    if (!article) throw new NotFoundError('Article not found');
    sendSuccess(res, article);
  } catch (err) {
    next(err);
  }
});

educationRouter.post(
  '/articles',
  authenticate,
  authorizeRoles(RoleCode.ADMIN),
  validate({ body: createArticleSchema }),
  async (req: Request, res: Response, next: NextFunction) => {
    try {
      const article = await prisma.educationalArticle.create({
        data: { ...req.body, authorId: req.user!.id },
      });
      sendSuccess(res, article, 'Educational article published', 201);
    } catch (err) {
      next(err);
    }
  }
);

/**
 * @openapi
 * /campaigns:
 *   get:
 *     tags: [Campaigns]
 *     summary: List community clean-up and environmental campaigns
 */
campaignsRouter.get('/', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const status = req.query.status as CampaignStatus | undefined;
    const campaigns = await prisma.campaign.findMany({
      where: status ? { status } : {},
      orderBy: { startDate: 'asc' },
      include: {
        _count: { select: { participants: true } },
        participants: req.user ? { where: { userId: req.user.id } } : false,
      },
    });
    const formatted = campaigns.map((c) => ({
      ...c,
      participantsCount: c._count.participants,
      isJoined: Array.isArray(c.participants) && c.participants.length > 0,
    }));
    sendSuccess(res, formatted);
  } catch (err) {
    next(err);
  }
});

campaignsRouter.get('/:id', optionalAuthenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const campaign = await prisma.campaign.findUnique({
      where: { id: String(req.params.id) },
      include: {
        _count: { select: { participants: true } },
        participants: {
          take: 20,
          include: { user: { select: { id: true, fullName: true, avatarUrl: true } } },
        },
      },
    });
    if (!campaign) throw new NotFoundError('Campaign not found');
    sendSuccess(res, campaign);
  } catch (err) {
    next(err);
  }
});

campaignsRouter.post('/:id/join', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const campaign = await prisma.campaign.findUnique({ where: { id: String(req.params.id) } });
    if (!campaign) throw new NotFoundError('Campaign not found');

    const existing = await prisma.campaignParticipant.findUnique({
      where: { campaignId_userId: { campaignId: campaign.id, userId: req.user!.id } },
    });
    if (existing) throw new ConflictError('You have already joined this campaign');

    const joined = await prisma.campaignParticipant.create({
      data: {
        campaignId: campaign.id,
        userId: req.user!.id,
        roleLabel: req.body?.roleLabel || 'Volunteer',
      },
    });
    sendSuccess(res, joined, 'Successfully joined campaign', 201);
  } catch (err) {
    next(err);
  }
});
