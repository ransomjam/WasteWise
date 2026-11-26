import crypto from 'crypto';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { OrganisationType, RoleCode } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { env } from '../../config/env';
import {
  BadRequestError,
  ConflictError,
  ForbiddenError,
  UnauthorizedError,
} from '../../shared/errors/AppError';
import { recordAuditLog } from '../../shared/utils/audit';

function hashToken(raw: string): string {
  return crypto.createHash('sha256').update(raw).digest('hex');
}

function mapRoleToOrgType(role: RoleCode): OrganisationType {
  switch (role) {
    case RoleCode.COLLECTOR:
      return OrganisationType.COLLECTOR_COMPANY;
    case RoleCode.RECYCLER:
      return OrganisationType.RECYCLER_MANUFACTURER;
    case RoleCode.COMPOST_BIOGAS_PRODUCER:
      return OrganisationType.COMPOST_PRODUCER;
    case RoleCode.BUYER:
      return OrganisationType.FARM_BUYER;
    case RoleCode.COMMUNITY_MEMBER:
      return OrganisationType.COMMUNITY_GROUP;
    default:
      return OrganisationType.BUSINESS;
  }
}

export class AuthService {
  private signAccessToken(userId: string, email: string, roles: RoleCode[]): string {
    return jwt.sign({ sub: userId, email, roles }, env.JWT_ACCESS_SECRET, {
      expiresIn: env.JWT_ACCESS_EXPIRES_IN as jwt.SignOptions['expiresIn'],
    });
  }

  private async issueRefreshToken(userId: string, deviceInfo?: string, ipAddress?: string) {
    const rawToken = crypto.randomBytes(48).toString('hex');
    const tokenHash = hashToken(rawToken);
    const expiresAt = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

    const record = await prisma.refreshToken.create({
      data: {
        userId,
        tokenHash,
        deviceInfo,
        ipAddress,
        expiresAt,
      },
    });

    return { rawToken, recordId: record.id, expiresAt };
  }

  private formatUser(user: {
    id: string;
    email: string;
    phone: string | null;
    fullName: string;
    avatarUrl: string | null;
    bio: string | null;
    producerSubType: string | null;
    status: string;
    emailVerified: boolean;
    preferredCurrency: string;
    createdAt: Date;
    userRoles: { isPrimary: boolean; role: { code: RoleCode; name: string } }[];
    organisationMemberships?: {
      memberRole: string;
      organisation: { id: string; name: string; type: string; verificationStatus: string };
    }[];
  }) {
    const roles = user.userRoles.map((ur) => ur.role.code);
    const primaryRole = user.userRoles.find((ur) => ur.isPrimary)?.role.code ?? roles[0];
    return {
      id: user.id,
      email: user.email,
      phone: user.phone,
      fullName: user.fullName,
      avatarUrl: user.avatarUrl,
      bio: user.bio,
      producerSubType: user.producerSubType,
      status: user.status,
      emailVerified: user.emailVerified,
      preferredCurrency: user.preferredCurrency,
      primaryRole,
      roles,
      organisations:
        user.organisationMemberships?.map((m) => ({
          ...m.organisation,
          memberRole: m.memberRole,
        })) ?? [],
      createdAt: user.createdAt,
    };
  }

  async register(
    input: {
      fullName: string;
      email: string;
      phone?: string;
      password: string;
      role: RoleCode;
      producerSubType?: string;
      organisationName?: string;
    },
    ipAddress?: string
  ) {
    // Strictly forbid self-assigning ADMIN via client registration
    if (input.role === RoleCode.ADMIN) {
      throw new ForbiddenError('Administrator role cannot be self-registered');
    }

    const existingEmail = await prisma.user.findUnique({ where: { email: input.email } });
    if (existingEmail) {
      throw new ConflictError('An account with this email already exists');
    }
    if (input.phone) {
      const existingPhone = await prisma.user.findUnique({ where: { phone: input.phone } });
      if (existingPhone) {
        throw new ConflictError('An account with this phone number already exists');
      }
    }

    const roleRecord = await prisma.role.upsert({
      where: { code: input.role },
      update: {},
      create: {
        code: input.role,
        name: input.role.replace(/_/g, ' '),
        description: `Role ${input.role}`,
        isPublic: true,
      },
    });

    const passwordHash = await bcrypt.hash(input.password, 12);

    const user = await prisma.$transaction(async (tx) => {
      const created = await tx.user.create({
        data: {
          fullName: input.fullName,
          email: input.email,
          phone: input.phone || null,
          passwordHash,
          producerSubType: input.producerSubType || null,
          userRoles: {
            create: {
              roleId: roleRecord.id,
              isPrimary: true,
            },
          },
        },
        include: {
          userRoles: { include: { role: true } },
          organisationMemberships: { include: { organisation: true } },
        },
      });

      if (input.organisationName) {
        await tx.organisation.create({
          data: {
            name: input.organisationName,
            type: mapRoleToOrgType(input.role),
            acceptedCategories: [],
            members: {
              create: { userId: created.id, memberRole: 'OWNER' },
            },
          },
        });
      }

      return tx.user.findUniqueOrThrow({
        where: { id: created.id },
        include: {
          userRoles: { include: { role: true } },
          organisationMemberships: { include: { organisation: true } },
        },
      });
    });

    const roles = user.userRoles.map((ur) => ur.role.code);
    const accessToken = this.signAccessToken(user.id, user.email, roles);
    const { rawToken: refreshToken } = await this.issueRefreshToken(user.id, undefined, ipAddress);

    await recordAuditLog({
      actorId: user.id,
      action: 'USER_REGISTERED',
      entityType: 'User',
      entityId: user.id,
      ipAddress,
      summary: `Registered with role ${input.role}`,
    });

    return {
      user: this.formatUser(user),
      tokens: {
        accessToken,
        refreshToken,
        tokenType: 'Bearer',
      },
    };
  }

  async login(
    input: { email: string; password: string; deviceInfo?: string },
    ipAddress?: string
  ) {
    const user = await prisma.user.findUnique({
      where: { email: input.email },
      include: {
        userRoles: { include: { role: true } },
        organisationMemberships: { include: { organisation: true } },
      },
    });

    if (!user || user.deletedAt) {
      throw new UnauthorizedError('Invalid email or password');
    }

    if (user.status === 'SUSPENDED' || user.status === 'DEACTIVATED') {
      throw new ForbiddenError('Your account has been suspended. Please contact support.');
    }

    const valid = await bcrypt.compare(input.password, user.passwordHash);
    if (!valid) {
      throw new UnauthorizedError('Invalid email or password');
    }

    await prisma.user.update({
      where: { id: user.id },
      data: { lastLoginAt: new Date() },
    });

    const roles = user.userRoles.map((ur) => ur.role.code);
    const accessToken = this.signAccessToken(user.id, user.email, roles);
    const { rawToken: refreshToken } = await this.issueRefreshToken(
      user.id,
      input.deviceInfo,
      ipAddress
    );

    return {
      user: this.formatUser(user),
      tokens: {
        accessToken,
        refreshToken,
        tokenType: 'Bearer',
      },
    };
  }

  async refresh(refreshTokenRaw: string, ipAddress?: string) {
    const tokenHash = hashToken(refreshTokenRaw);
    const existing = await prisma.refreshToken.findUnique({
      where: { tokenHash },
      include: {
        user: {
          include: {
            userRoles: { include: { role: true } },
            organisationMemberships: { include: { organisation: true } },
          },
        },
      },
    });

    if (!existing || existing.revokedAt || existing.expiresAt < new Date()) {
      // Reuse detection: if token was already revoked, revoke all active tokens for safety
      if (existing?.revokedAt) {
        await prisma.refreshToken.updateMany({
          where: { userId: existing.userId, revokedAt: null },
          data: { revokedAt: new Date() },
        });
      }
      throw new UnauthorizedError('Invalid or expired refresh token');
    }

    if (existing.user.status === 'SUSPENDED' || existing.user.status === 'DEACTIVATED') {
      throw new ForbiddenError('Account is suspended');
    }

    // Rotate refresh token
    const nextToken = await this.issueRefreshToken(existing.userId, existing.deviceInfo ?? undefined, ipAddress);
    await prisma.refreshToken.update({
      where: { id: existing.id },
      data: { revokedAt: new Date(), replacedById: nextToken.recordId },
    });

    const roles = existing.user.userRoles.map((ur) => ur.role.code);
    const accessToken = this.signAccessToken(existing.user.id, existing.user.email, roles);

    return {
      user: this.formatUser(existing.user),
      tokens: {
        accessToken,
        refreshToken: nextToken.rawToken,
        tokenType: 'Bearer',
      },
    };
  }

  async logout(userId: string, refreshTokenRaw?: string) {
    if (refreshTokenRaw) {
      const tokenHash = hashToken(refreshTokenRaw);
      await prisma.refreshToken.updateMany({
        where: { userId, tokenHash, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    } else {
      await prisma.refreshToken.updateMany({
        where: { userId, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }
    return { loggedOut: true };
  }

  async forgotPassword(email: string) {
    const user = await prisma.user.findUnique({ where: { email } });
    // Always return generic confirmation to prevent account enumeration
    if (!user || user.deletedAt) {
      return { message: 'If an account exists for that email, a reset OTP has been generated.' };
    }

    const otpCode = String(Math.floor(100000 + Math.random() * 900000));
    const tokenHash = hashToken(`${user.id}:${otpCode}:${Date.now()}`);
    await prisma.passwordResetToken.create({
      data: {
        userId: user.id,
        tokenHash,
        otpCode,
        expiresAt: new Date(Date.now() + 15 * 60 * 1000),
      },
    });

    return {
      message: 'If an account exists for that email, a reset OTP has been generated.',
      // Exposed only in non-production environments for automated testing & dev
      ...(env.NODE_ENV !== 'production' ? { devOtp: otpCode } : {}),
    };
  }

  async resetPassword(email: string, otpCode: string, newPassword: string) {
    const user = await prisma.user.findUnique({ where: { email } });
    if (!user) {
      throw new BadRequestError('Invalid OTP or email');
    }

    const record = await prisma.passwordResetToken.findFirst({
      where: {
        userId: user.id,
        otpCode,
        usedAt: null,
        expiresAt: { gt: new Date() },
      },
      orderBy: { createdAt: 'desc' },
    });

    if (!record) {
      throw new BadRequestError('Invalid or expired OTP code');
    }

    const passwordHash = await bcrypt.hash(newPassword, 12);

    await prisma.$transaction([
      prisma.user.update({ where: { id: user.id }, data: { passwordHash } }),
      prisma.passwordResetToken.update({ where: { id: record.id }, data: { usedAt: new Date() } }),
      prisma.refreshToken.updateMany({
        where: { userId: user.id, revokedAt: null },
        data: { revokedAt: new Date() },
      }),
    ]);

    return { reset: true };
  }

  async me(userId: string) {
    const user = await prisma.user.findUniqueOrThrow({
      where: { id: userId },
      include: {
        userRoles: { include: { role: true } },
        organisationMemberships: { include: { organisation: true } },
      },
    });
    return this.formatUser(user);
  }
}

export const authService = new AuthService();
