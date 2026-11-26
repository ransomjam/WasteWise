# WasteWise Production Deployment Guide (Render + Cloudflare R2)

This guide provides directive instructions for deploying the WasteWise backend API to Render, setting up **Cloudflare R2** for persistent media storage, and deploying the database.

---

## Prerequisites
- A Render account (`https://render.com`) connected to your GitHub repository.
- A Cloudflare account (`https://dash.cloudflare.com`) with R2 enabled (10GB free storage/month, zero egress fees).
- A GitHub account with the WasteWise repository.

---

## Step 1: Set Up Cloudflare R2 Storage (Persistent Media Storage)

WasteWise stores waste listing photos, weighing slips, and delivery confirmation images directly in **Cloudflare R2**. Render's ephemeral filesystem must never be used for persistent uploads.

### 1.1 Create the R2 Bucket
1. Log in to the [Cloudflare Dashboard](https://dash.cloudflare.com/).
2. In the left navigation, click **R2**.
3. Click **Create bucket**.
4. Name the bucket: `wastewise-media` (or a name of your choice).
5. Choose **Automatic** (or your preferred geographic region) and click **Create Bucket**.

### 1.2 Enable Public Access to the Bucket
1. In your `wastewise-media` bucket settings, navigate to the **Settings** tab.
2. Scroll to **Public Access**.
3. Under **R2.dev subdomain**, click **Allow Access** (and type `allow` to confirm).
   - This provides a public URL in the format: `https://pub-<unique-hash>.r2.dev`.
   - *Alternative (Custom Domain):* Click **Connect Domain** to bind a domain like `media.wastewise.app`.
4. Copy your public URL (e.g. `https://pub-xxxxxx.r2.dev`). This is your `R2_PUBLIC_URL`.

### 1.3 Create R2 API Credentials (Access Key & Secret Key)
1. In the Cloudflare Dashboard, go back to **R2** (overview page).
2. On the right side, click **Manage R2 API Tokens**.
3. Click **Create API token**.
4. Configure the token:
   - **Token Name:** `wastewise-backend-token`
   - **Permissions:** **Object Read & Write** (Admin Read & Write is also acceptable)
   - **Specify bucket(s):** Apply to `wastewise-media` (or All buckets)
   - **TTL:** Forever (or your security policy)
5. Click **Create API Token**.
6. Immediately copy the following values:
   - **Access Key ID** (maps to `R2_ACCESS_KEY_ID`)
   - **Secret Access Key** (maps to `R2_SECRET_ACCESS_KEY`)
7. Find your **Account ID**:
   - In Cloudflare Dashboard, look at the URL or right sidebar for your 32-character **Account ID**.
   - (Or copy the endpoint URL: `https://<ACCOUNT_ID>.r2.cloudflarestorage.com`).
   - This maps to `R2_ACCOUNT_ID`.

---

## Step 2: Create the Render PostgreSQL Database

1. In the [Render Dashboard](https://dashboard.render.com/), click **New + -> PostgreSQL**.
2. Set:
   - **Name:** `wastewise-db`
   - **Database:** `wastewise`
   - **User:** `wastewise_user`
   - **Region:** Pick the closest region to your users (e.g., Frankfurt or Oregon)
   - **Plan:** Free or Starter
3. Click **Create Database**.
4. Wait for it to become available, then copy the **Internal Database URL** (e.g., `postgresql://wastewise_user:...@dpg-...-a/wastewise`).

---

## Step 3: Create the Render Web Service for the API

1. In the Render Dashboard, click **New + -> Web Service**.
2. Connect your GitHub repository: `https://github.com/ransomjam/WasteWise.git`.
3. Set the following configuration:
   - **Name:** `wastewise-api`
   - **Region:** Same region as your database.
   - **Root Directory:** `backend`
   - **Environment:** `Node`
   - **Build Command:**
     ```bash
     npm ci && npx prisma generate && npm run build
     ```
   - **Start Command:**
     ```bash
     npx prisma migrate deploy && npm start
     ```
   - **Health Check Path:** `/health`
   - **Auto-Deploy:** `Yes`

---

## Step 4: Configure Render Environment Variables

In your Render Web Service, go to **Environment** tab and add the following:

| Key | Value | Explanation |
| :--- | :--- | :--- |
| `NODE_ENV` | `production` | Production mode |
| `API_PREFIX` | `/api/v1` | API version prefix |
| `DATABASE_URL` | `postgresql://...` | Render Internal Database URL from Step 2 |
| `JWT_ACCESS_SECRET` | *(click Generate)* | 64+ char random string |
| `JWT_REFRESH_SECRET` | *(click Generate)* | 64+ char random string |
| `CORS_ORIGIN` | `*` (or your web URL) | Allowed CORS origins |
| `STORAGE_PROVIDER` | `r2` | Tells the backend to use Cloudflare R2 |
| `R2_ACCOUNT_ID` | `<your-32-char-account-id>` | Cloudflare Account ID |
| `R2_ACCESS_KEY_ID` | `<your-r2-access-key-id>` | R2 API Token Access Key |
| `R2_SECRET_ACCESS_KEY` | `<your-r2-secret-access-key>` | R2 API Token Secret Key |
| `R2_BUCKET_NAME` | `wastewise-media` | Name of your R2 bucket |
| `R2_PUBLIC_URL` | `https://pub-xxxxxx.r2.dev` | Public URL / custom domain from Step 1.2 |
| `ADMIN_BOOTSTRAP_EMAIL` | `admin@wastewise.app` | Initial admin account email |
| `ADMIN_BOOTSTRAP_PASSWORD` | `YourStrongAdminPassword!2026` | Initial admin account password |

Click **Save Changes**. Render will automatically trigger a build and deploy.

---

## Step 5: Run Database Seed (Initial Roles, Categories, Demo Data)

Once the service is deployed:
1. Go to the Render Web Service **Shell** tab.
2. Run:
   ```bash
   npm run prisma:seed
   ```
3. You will see:
   ```text
   Seeding WasteWise database...
   WasteWise database seeded successfully!
   ```

---

## Step 6: Verify Production Endpoints

1. **Health Check:**
   ```bash
   curl https://<your-render-service>.onrender.com/health
   ```
   Response:
   ```json
   {
     "status": "ok",
     "service": "wastewise-api",
     "environment": "production",
     "dependencies": {
       "database": "up",
       "storageProvider": "r2"
     }
   }
   ```
2. **Swagger Documentation:**
   Open `https://<your-render-service>.onrender.com/api/docs` in your browser.

---

## Step 7: Build & Distribute the Flutter Mobile Application

Build the mobile application pointing to your production Render API:

```bash
cd mobile

# Build Android APK for testing or direct install
flutter build apk --release \
  --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com/api/v1

# Build Android App Bundle (for Google Play Store upload)
flutter build appbundle --release \
  --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com/api/v1

# Build iOS IPA (on macOS)
flutter build ipa --release \
  --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com/api/v1
```
