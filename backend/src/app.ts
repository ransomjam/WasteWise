import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import pinoHttp from 'pino-http';
import swaggerUi from 'swagger-ui-express';
import { env } from './config/env';
import { logger } from './config/logger';
import { prisma } from './config/prisma';
import { swaggerSpec } from './config/swagger';
import { errorHandler } from './middleware/error.middleware';

import authRoutes from './modules/auth/auth.routes';
import usersRoutes from './modules/users/users.routes';
import organisationsRoutes from './modules/organisations/organisations.routes';
import wasteRoutes from './modules/waste-listings/waste.routes';
import materialRequirementsRoutes from './modules/material-requirements/material-requirements.routes';
import marketplaceRoutes from './modules/marketplace/marketplace.routes';
import matchingRoutes from './modules/matching/matching.routes';
import collectionsRoutes from './modules/collections/collections.routes';
import transactionsRoutes from './modules/transactions/transactions.routes';
import recoveryRoutes from './modules/resource-recovery/recovery.routes';
import { educationRouter, campaignsRouter } from './modules/education/education.routes';
import notificationsRoutes from './modules/notifications/notifications.routes';
import { feedbackRouter, complaintsRouter } from './modules/feedback/feedback.routes';
import analyticsRoutes from './modules/analytics/analytics.routes';
import adminRoutes from './modules/admin/admin.routes';

export function createApp() {
  const app = express();

  app.set('trust proxy', 1);

  // Security headers
  app.use(helmet());

  // CORS configuration
  const allowedOrigins = env.CORS_ORIGIN.split(',').map((o) => o.trim());
  app.use(
    cors({
      origin: (origin, callback) => {
        if (!origin || allowedOrigins.includes('*') || allowedOrigins.includes(origin)) {
          callback(null, true);
        } else {
          callback(new Error('Not allowed by CORS'));
        }
      },
      credentials: true,
    })
  );

  // Request parsing
  app.use(express.json({ limit: '5mb' }));
  app.use(express.urlencoded({ extended: true, limit: '5mb' }));

  // Structured logging
  if (env.NODE_ENV !== 'test') {
    app.use(pinoHttp({ logger }));
  }

  // Global & Auth rate limiting
  const apiLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    max: env.NODE_ENV === 'test' ? 10000 : 500,
    standardHeaders: true,
    legacyHeaders: false,
  });

  const authLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    max: env.NODE_ENV === 'test' ? 1000 : 40,
    standardHeaders: true,
    legacyHeaders: false,
  });

  /**
   * @openapi
   * /health:
   *   get:
   *     tags: [System]
   *     summary: Health check verifying API and PostgreSQL database connectivity
   *     security: []
   */
  app.get('/health', async (_req, res) => {
    try {
      await prisma.$queryRaw`SELECT 1`;
      res.status(200).json({
        status: 'ok',
        service: 'wastewise-api',
        environment: env.NODE_ENV,
        timestamp: new Date().toISOString(),
        dependencies: {
          database: 'up',
          storageProvider: env.STORAGE_PROVIDER,
        },
      });
    } catch {
      res.status(503).json({
        status: 'degraded',
        service: 'wastewise-api',
        dependencies: {
          database: 'down',
        },
      });
    }
  });

  // Swagger / OpenAPI Documentation
  app.use('/api/docs', swaggerUi.serve, swaggerUi.setup(swaggerSpec));
  app.get('/api/docs.json', (_req, res) => res.json(swaggerSpec));

  // Versioned API routes
  const v1 = express.Router();
  v1.use(apiLimiter);
  v1.use('/auth', authLimiter, authRoutes);
  v1.use('/users', usersRoutes);
  v1.use('/organisations', organisationsRoutes);
  v1.use('/waste', wasteRoutes);
  v1.use('/material-requirements', materialRequirementsRoutes);
  v1.use('/marketplace', marketplaceRoutes);
  v1.use('/matching', matchingRoutes);
  v1.use('/collections', collectionsRoutes);
  v1.use('/transactions', transactionsRoutes);
  v1.use('/recovery', recoveryRoutes);
  v1.use('/education', educationRouter);
  v1.use('/campaigns', campaignsRouter);
  v1.use('/notifications', notificationsRoutes);
  v1.use('/feedback', feedbackRouter);
  v1.use('/complaints', complaintsRouter);
  v1.use('/analytics', analyticsRoutes);
  v1.use('/admin', adminRoutes);

  app.use(env.API_PREFIX, v1);

  // 404 Handler
  app.use((req, res) => {
    res.status(404).json({
      success: false,
      code: 'NOT_FOUND',
      message: `Route ${req.method} ${req.originalUrl} not found`,
    });
  });

  // Centralized Error Handler
  app.use(errorHandler);

  return app;
}
