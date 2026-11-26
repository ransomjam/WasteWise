import multer from 'multer';

// Use memory storage exclusively so files are never persisted to Render's ephemeral filesystem.
export const memoryUpload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 8 * 1024 * 1024, // 8MB max
    files: 5,
  },
});
