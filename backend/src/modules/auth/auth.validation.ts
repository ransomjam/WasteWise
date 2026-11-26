import { z } from 'zod';
import { RoleCode } from '@prisma/client';

const publicRoles = [
  RoleCode.WASTE_PRODUCER,
  RoleCode.COLLECTOR,
  RoleCode.RECYCLER,
  RoleCode.COMPOST_BIOGAS_PRODUCER,
  RoleCode.BUYER,
  RoleCode.COMMUNITY_MEMBER,
] as const;

export const registerSchema = z.object({
  fullName: z.string().trim().min(2, 'Full name must be at least 2 characters').max(120),
  email: z.string().trim().email('Valid email is required').toLowerCase(),
  phone: z.string().trim().min(6, 'Valid phone number is required').max(25).optional(),
  password: z
    .string()
    .min(8, 'Password must be at least 8 characters')
    .max(100),
  role: z.enum(publicRoles).default(RoleCode.WASTE_PRODUCER),
  producerSubType: z.string().trim().max(60).optional(),
  organisationName: z.string().trim().min(2).max(150).optional(),
});

export const loginSchema = z.object({
  email: z.string().trim().email().toLowerCase(),
  password: z.string().min(1, 'Password is required'),
  deviceInfo: z.string().max(200).optional(),
});

export const refreshSchema = z.object({
  refreshToken: z.string().min(10, 'Refresh token is required'),
});

export const logoutSchema = z.object({
  refreshToken: z.string().min(10).optional(),
});

export const forgotPasswordSchema = z.object({
  email: z.string().trim().email().toLowerCase(),
});

export const resetPasswordSchema = z.object({
  email: z.string().trim().email().toLowerCase(),
  otpCode: z.string().trim().length(6, 'OTP must be 6 digits'),
  newPassword: z.string().min(8, 'Password must be at least 8 characters').max(100),
});
