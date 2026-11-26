import crypto from 'crypto';
import { v2 as cloudinary } from 'cloudinary';
import { env } from '../../config/env';
import { logger } from '../../config/logger';
import { BadRequestError } from '../errors/AppError';

const ALLOWED_MIME_TYPES = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
  'application/pdf',
]);

const MAX_FILE_SIZE_BYTES = 8 * 1024 * 1024; // 8 MB

if (env.STORAGE_PROVIDER === 'cloudinary' && env.CLOUDINARY_CLOUD_NAME) {
  cloudinary.config({
    cloud_name: env.CLOUDINARY_CLOUD_NAME,
    api_key: env.CLOUDINARY_API_KEY,
    api_secret: env.CLOUDINARY_API_SECRET,
  });
}

export interface UploadedMediaResult {
  url: string;
  publicId: string;
  provider: string;
}

// AWS SigV4 implementation for Cloudflare R2 without extra dependencies
function hmac(key: string | Buffer, str: string): Buffer {
  return crypto.createHmac('sha256', key).update(str).digest();
}

function hashSha256(data: string | Buffer): string {
  return crypto.createHash('sha256').update(data).digest('hex');
}

async function uploadToCloudflareR2(
  file: Express.Multer.File,
  key: string
): Promise<string> {
  const accountId = env.R2_ACCOUNT_ID;
  const accessKeyId = env.R2_ACCESS_KEY_ID;
  const secretAccessKey = env.R2_SECRET_ACCESS_KEY;
  const bucketName = env.R2_BUCKET_NAME;
  const publicUrl = env.R2_PUBLIC_URL;

  if (!accountId || !accessKeyId || !secretAccessKey || !bucketName) {
    throw new BadRequestError('Cloudflare R2 storage credentials (R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET_NAME) are required.');
  }

  const host = `${accountId}.r2.cloudflarestorage.com`;
  const endpoint = `https://${host}`;
  const region = 'auto';
  const service = 's3';

  const now = new Date();
  const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, '');
  const dateStamp = amzDate.slice(0, 8);

  const payloadHash = hashSha256(file.buffer);
  const path = `/${bucketName}/${key}`;

  const canonicalHeaders =
    `content-type:${file.mimetype}\n` +
    `host:${host}\n` +
    `x-amz-content-sha256:${payloadHash}\n` +
    `x-amz-date:${amzDate}\n`;
  const signedHeaders = 'content-type;host;x-amz-content-sha256;x-amz-date';

  const canonicalRequest =
    `PUT\n` +
    `${path}\n` +
    `\n` +
    `${canonicalHeaders}\n` +
    `${signedHeaders}\n` +
    `${payloadHash}`;

  const algorithm = 'AWS4-HMAC-SHA256';
  const credentialScope = `${dateStamp}/${region}/${service}/aws4_request`;
  const stringToSign =
    `${algorithm}\n` +
    `${amzDate}\n` +
    `${credentialScope}\n` +
    `${hashSha256(canonicalRequest)}`;

  const kDate = hmac(`AWS4${secretAccessKey}`, dateStamp);
  const kRegion = hmac(kDate, region);
  const kService = hmac(kRegion, service);
  const kSigning = hmac(kService, 'aws4_request');
  const signature = crypto.createHmac('sha256', kSigning).update(stringToSign).digest('hex');

  const authorizationHeader =
    `${algorithm} Credential=${accessKeyId}/${credentialScope}, SignedHeaders=${signedHeaders}, Signature=${signature}`;

  const url = `${endpoint}${path}`;

  const response = await fetch(url, {
    method: 'PUT',
    headers: {
      Host: host,
      'Content-Type': file.mimetype,
      'x-amz-date': amzDate,
      'x-amz-content-sha256': payloadHash,
      Authorization: authorizationHeader,
    },
    body: file.buffer,
  });

  if (!response.ok) {
    const errorText = await response.text();
    logger.error({ status: response.status, errorText }, 'Cloudflare R2 upload failed');
    throw new BadRequestError(`Cloudflare R2 upload failed with HTTP ${response.status}`);
  }

  if (publicUrl && publicUrl.trim().length > 0) {
    const cleanPublic = publicUrl.trim().replace(/\/+$/, '');
    return `${cleanPublic}/${key}`;
  }
  return `https://${bucketName}.${accountId}.r2.cloudflarestorage.com/${key}`;
}

export async function uploadMediaBuffer(
  file: Express.Multer.File,
  folder = 'wastewise/listings'
): Promise<UploadedMediaResult> {
  if (!ALLOWED_MIME_TYPES.has(file.mimetype)) {
    throw new BadRequestError(`Unsupported file type: ${file.mimetype}. Allowed: JPEG, PNG, WEBP, PDF.`);
  }
  if (file.size > MAX_FILE_SIZE_BYTES) {
    throw new BadRequestError('File size exceeds maximum limit of 8MB.');
  }

  const ext = file.originalname.split('.').pop() || 'jpg';
  const safeBaseName = file.originalname.replace(/[^a-zA-Z0-9_-]/g, '_');
  const key = `${folder}/${Date.now()}-${safeBaseName}.${ext}`;

  // 1. Cloudflare R2 Storage Provider (Primary production recommendation)
  if (env.STORAGE_PROVIDER === 'r2') {
    const r2Url = await uploadToCloudflareR2(file, key);
    return {
      url: r2Url,
      publicId: key,
      provider: 'r2',
    };
  }

  // 2. Cloudinary Storage Provider (Supported alternative)
  if (env.STORAGE_PROVIDER === 'cloudinary' && env.CLOUDINARY_CLOUD_NAME && env.CLOUDINARY_API_KEY) {
    return new Promise((resolve, reject) => {
      const uploadStream = cloudinary.uploader.upload_stream(
        {
          folder,
          resource_type: file.mimetype === 'application/pdf' ? 'raw' : 'image',
        },
        (error, result) => {
          if (error || !result) {
            logger.error({ error }, 'Cloudinary upload failed');
            return reject(new BadRequestError('Media upload to cloud storage failed'));
          }
          return resolve({
            url: result.secure_url,
            publicId: result.public_id,
            provider: 'cloudinary',
          });
        }
      );
      uploadStream.end(file.buffer);
    });
  }

  // 3. Memory fallback for local dev / testing when credentials are not configured
  const base64 = file.buffer.toString('base64');
  return {
    url: `data:${file.mimetype};base64,${base64}`,
    publicId: key,
    provider: 'memory',
  };
}
