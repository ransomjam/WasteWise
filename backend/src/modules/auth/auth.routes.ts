import { Router, Request, Response, NextFunction } from 'express';
import { authService } from './auth.service';
import {
  forgotPasswordSchema,
  loginSchema,
  logoutSchema,
  refreshSchema,
  registerSchema,
  resetPasswordSchema,
} from './auth.validation';
import { validate } from '../../middleware/validate.middleware';
import { authenticate } from '../../middleware/auth.middleware';
import { sendSuccess } from '../../shared/utils/helpers';

const router = Router();

/**
 * @openapi
 * /auth/register:
 *   post:
 *     tags: [Auth]
 *     summary: Register a new stakeholder account
 *     security: []
 *     responses:
 *       201:
 *         description: Registered successfully
 */
router.post('/register', validate({ body: registerSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.register(req.body, req.ip);
    sendSuccess(res, data, 'Account created successfully', 201);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /auth/login:
 *   post:
 *     tags: [Auth]
 *     summary: Authenticate user and issue JWT tokens
 *     security: []
 *     responses:
 *       200:
 *         description: Login successful
 */
router.post('/login', validate({ body: loginSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.login(req.body, req.ip);
    sendSuccess(res, data, 'Login successful');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /auth/refresh:
 *   post:
 *     tags: [Auth]
 *     summary: Rotate refresh token and obtain a new access token
 *     security: []
 */
router.post('/refresh', validate({ body: refreshSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.refresh(req.body.refreshToken, req.ip);
    sendSuccess(res, data, 'Token refreshed');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /auth/logout:
 *   post:
 *     tags: [Auth]
 *     summary: Revoke current or all refresh tokens
 */
router.post('/logout', authenticate, validate({ body: logoutSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.logout(req.user!.id, req.body.refreshToken);
    sendSuccess(res, data, 'Logged out successfully');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /auth/forgot-password:
 *   post:
 *     tags: [Auth]
 *     summary: Request password reset OTP
 *     security: []
 */
router.post('/forgot-password', validate({ body: forgotPasswordSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.forgotPassword(req.body.email);
    sendSuccess(res, data, data.message);
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /auth/reset-password:
 *   post:
 *     tags: [Auth]
 *     summary: Reset password using OTP
 *     security: []
 */
router.post('/reset-password', validate({ body: resetPasswordSchema }), async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.resetPassword(req.body.email, req.body.otpCode, req.body.newPassword);
    sendSuccess(res, data, 'Password reset successful');
  } catch (err) {
    next(err);
  }
});

/**
 * @openapi
 * /auth/me:
 *   get:
 *     tags: [Auth]
 *     summary: Get currently authenticated user profile
 */
router.get('/me', authenticate, async (req: Request, res: Response, next: NextFunction) => {
  try {
    const data = await authService.me(req.user!.id);
    sendSuccess(res, data);
  } catch (err) {
    next(err);
  }
});

export default router;
