import { describe, it, expect, beforeAll, afterAll } from 'vitest';
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/config/prisma';
import { evaluateMatchScore } from '../src/modules/matching/matching.service';

const app = createApp();

describe('WasteWise API End-to-End & Security Test Suite', () => {
  const uniqueSuffix = Date.now();
  const producerEmail = `producer_${uniqueSuffix}@wastewise.test`;
  const collectorEmail = `collector_${uniqueSuffix}@wastewise.test`;
  const recyclerEmail = `recycler_${uniqueSuffix}@wastewise.test`;
  const password = 'TestPassword!2026';

  let producerToken = '';
  let producerRefreshToken = '';
  let producerId = '';
  let collectorToken = '';
  let recyclerToken = '';
  let adminToken = '';

  let recyclableCategoryId = '';
  let petWasteTypeId = '';
  let createdListingId = '';
  let createdRequirementId = '';
  let createdCollectionId = '';
  let createdTransactionId = '';

  beforeAll(async () => {
    const recyclableCat = await prisma.wasteCategory.findUniqueOrThrow({
      where: { slug: 'recyclable' },
      include: { wasteTypes: true },
    });
    recyclableCategoryId = recyclableCat.id;
    petWasteTypeId = recyclableCat.wasteTypes[0].id;
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  describe('1. System Health & OpenAPI Docs', () => {
    it('GET /health reports database up and service ok', async () => {
      const res = await request(app).get('/health');
      expect(res.status).toBe(200);
      expect(res.body.status).toBe('ok');
      expect(res.body.dependencies.database).toBe('up');
    });

    it('GET /api/docs.json returns OpenAPI specification', async () => {
      const res = await request(app).get('/api/docs.json');
      expect(res.status).toBe(200);
      expect(res.body.openapi).toBe('3.0.3');
    });
  });

  describe('2. Authentication & Authorisation (RBAC)', () => {
    it('rejects client-side ADMIN self-registration', async () => {
      const res = await request(app).post('/api/v1/auth/register').send({
        fullName: 'Malicious Admin',
        email: `evil_${uniqueSuffix}@wastewise.test`,
        password,
        role: 'ADMIN',
      });
      expect(res.status).toBe(400);
    });

    it('registers a Waste Producer, Collector, and Recycler', async () => {
      const pRes = await request(app).post('/api/v1/auth/register').send({
        fullName: 'Test Producer',
        email: producerEmail,
        phone: `+23761${String(uniqueSuffix).slice(-7)}`,
        password,
        role: 'WASTE_PRODUCER',
        producerSubType: 'Restaurant',
      });
      expect(pRes.status).toBe(201);
      expect(pRes.body.data.tokens.accessToken).toBeTruthy();
      producerToken = pRes.body.data.tokens.accessToken;
      producerRefreshToken = pRes.body.data.tokens.refreshToken;
      producerId = pRes.body.data.user.id;

      const cRes = await request(app).post('/api/v1/auth/register').send({
        fullName: 'Test Collector',
        email: collectorEmail,
        password,
        role: 'COLLECTOR',
        organisationName: `FastCollect ${uniqueSuffix}`,
      });
      expect(cRes.status).toBe(201);
      collectorToken = cRes.body.data.tokens.accessToken;

      const rRes = await request(app).post('/api/v1/auth/register').send({
        fullName: 'Test Recycler',
        email: recyclerEmail,
        password,
        role: 'RECYCLER',
        organisationName: `EcoRecycle ${uniqueSuffix}`,
      });
      expect(rRes.status).toBe(201);
      recyclerToken = rRes.body.data.tokens.accessToken;
    });

    it('rotates refresh token and rejects reused revoked token', async () => {
      const firstRefresh = await request(app)
        .post('/api/v1/auth/refresh')
        .send({ refreshToken: producerRefreshToken });
      expect(firstRefresh.status).toBe(200);
      expect(firstRefresh.body.data.tokens.refreshToken).not.toBe(producerRefreshToken);

      // Reusing old token must fail
      const reuseAttempt = await request(app)
        .post('/api/v1/auth/refresh')
        .send({ refreshToken: producerRefreshToken });
      expect(reuseAttempt.status).toBe(401);

      // Re-login to obtain fresh access token
      const loginRes = await request(app)
        .post('/api/v1/auth/login')
        .send({ email: producerEmail, password });
      expect(loginRes.status).toBe(200);
      producerToken = loginRes.body.data.tokens.accessToken;
    });

    it('blocks non-admin users from accessing /admin/dashboard', async () => {
      const res = await request(app)
        .get('/api/v1/admin/dashboard')
        .set('Authorization', `Bearer ${producerToken}`);
      expect(res.status).toBe(403);
    });

    it('allows seeded administrator to authenticate and access /admin/dashboard', async () => {
      const login = await request(app).post('/api/v1/auth/login').send({
        email: process.env.ADMIN_BOOTSTRAP_EMAIL || 'admin@wastewise.app',
        password: process.env.ADMIN_BOOTSTRAP_PASSWORD || 'AdminWasteWise!2026',
      });
      expect(login.status).toBe(200);
      adminToken = login.body.data.tokens.accessToken;

      const adminRes = await request(app)
        .get('/api/v1/admin/dashboard')
        .set('Authorization', `Bearer ${adminToken}`);
      expect(adminRes.status).toBe(200);
      expect(adminRes.body.data.summary.totalUsers).toBeGreaterThan(0);
    });
  });

  describe('3. Waste Listings, Material Requirements & Matching Engine', () => {
    it('evaluates deterministic match scores and blocks unauthorised hazardous matching', () => {
      const strong = evaluateMatchScore(
        {
          categoryId: 'cat-1',
          wasteTypeId: 'type-1',
          estimatedQuantity: 300,
          unit: 'KG',
          city: 'Bambili',
          latitude: 6.0,
          longitude: 10.25,
          askingPricePerUnit: 150,
          isFreeForRecovery: false,
          qualityGrade: 'Clean',
          category: { name: 'Recyclable', requiresAuthorised: false },
          wasteType: { name: 'PET Plastic Bottles' },
        },
        {
          categoryId: 'cat-1',
          wasteTypeId: 'type-1',
          minAcceptableQty: 100,
          maxAcceptableQty: 1000,
          requiredQuantity: 500,
          unit: 'KG',
          preferredCity: 'Bambili',
          preferredLatitude: 6.01,
          preferredLongitude: 10.26,
          maxRadiusKm: 50,
          offeredPricePerUnit: 160,
          qualityRequirements: null,
          organisation: { isAuthorisedHazardous: false, name: 'GreenLoop' },
        }
      );
      expect(strong).not.toBeNull();
      expect(strong!.score).toBeGreaterThanOrEqual(90);
      expect(strong!.explanations.length).toBeGreaterThanOrEqual(3);

      const blockedHazardous = evaluateMatchScore(
        {
          categoryId: 'cat-haz',
          wasteTypeId: 'type-ewaste',
          estimatedQuantity: 50,
          unit: 'KG',
          city: 'Bambili',
          latitude: null,
          longitude: null,
          askingPricePerUnit: 0,
          isFreeForRecovery: true,
          qualityGrade: null,
          category: { name: 'Specialised', requiresAuthorised: true },
          wasteType: { name: 'E-Waste' },
        },
        {
          categoryId: 'cat-haz',
          wasteTypeId: 'type-ewaste',
          minAcceptableQty: 10,
          maxAcceptableQty: 500,
          requiredQuantity: 100,
          unit: 'KG',
          preferredCity: 'Bambili',
          preferredLatitude: null,
          preferredLongitude: null,
          maxRadiusKm: 50,
          offeredPricePerUnit: 0,
          qualityRequirements: null,
          organisation: { isAuthorisedHazardous: false, name: 'Unlicensed Org' },
        }
      );
      expect(blockedHazardous).toBeNull();
    });

    it('creates a waste listing and enforces ownership protection on updates', async () => {
      const createRes = await request(app)
        .post('/api/v1/waste/listings')
        .set('Authorization', `Bearer ${producerToken}`)
        .send({
          categoryId: recyclableCategoryId,
          wasteTypeId: petWasteTypeId,
          title: 'Clean Sorted PET Bottles Batch',
          description: 'Baled PET plastic bottles from university cafeteria',
          estimatedQuantity: 250,
          unit: 'KG',
          askingPricePerUnit: 150,
          locationName: 'Bambili Campus Gate',
          city: 'Bambili',
          latitude: 6.0085,
          longitude: 10.2582,
        });
      expect(createRes.status).toBe(201);
      createdListingId = createRes.body.data.id;

      // Another user cannot edit producer's listing
      const hijackRes = await request(app)
        .patch(`/api/v1/waste/listings/${createdListingId}`)
        .set('Authorization', `Bearer ${recyclerToken}`)
        .send({ title: 'Hijacked Title' });
      expect(hijackRes.status).toBe(403);
    });

    it('publishes a material requirement and computes supply-demand matches', async () => {
      const reqRes = await request(app)
        .post('/api/v1/material-requirements')
        .set('Authorization', `Bearer ${recyclerToken}`)
        .send({
          categoryId: recyclableCategoryId,
          wasteTypeId: petWasteTypeId,
          title: 'Need Sorted PET Bottles in Bambili',
          description: 'Buying clean PET weekly for recycling plant',
          requiredQuantity: 1000,
          minAcceptableQty: 100,
          maxAcceptableQty: 2000,
          unit: 'KG',
          offeredPricePerUnit: 160,
          preferredCity: 'Bambili',
          preferredLatitude: 6.01,
          preferredLongitude: 10.26,
        });
      expect(reqRes.status).toBe(201);
      createdRequirementId = reqRes.body.data.id;

      const matchRes = await request(app)
        .get(`/api/v1/matching/listings/${createdListingId}`)
        .set('Authorization', `Bearer ${producerToken}`);
      expect(matchRes.status).toBe(200);
      expect(matchRes.body.data.length).toBeGreaterThan(0);
      expect(matchRes.body.data.some((m: { requirementId: string }) => m.requirementId === createdRequirementId)).toBe(true);
    });
  });

  describe('4. Collection Workflow, Weighing & Delivery Confirmation', () => {
    it('schedules collection, accepts as collector, weighs, delivers, and confirms delivery', async () => {
      const createCol = await request(app)
        .post('/api/v1/collections')
        .set('Authorization', `Bearer ${producerToken}`)
        .send({
          listingId: createdListingId,
          pickupLocationText: 'Bambili Campus Gate',
          deliveryLocationText: 'EcoRecycle Plant, Bamenda',
          scheduledDate: '2026-12-01T09:00:00Z',
          preferredTimeWindow: '9:00 AM - 12:00 PM',
          estimatedQuantity: 250,
          unit: 'KG',
        });
      expect(createCol.status).toBe(201);
      createdCollectionId = createCol.body.data.id;

      // Collector accepts
      const assignRes = await request(app)
        .post(`/api/v1/collections/${createdCollectionId}/assign`)
        .set('Authorization', `Bearer ${collectorToken}`)
        .send({ action: 'ACCEPT', notes: 'Heading over with truck' });
      expect(assignRes.status).toBe(200);
      expect(assignRes.body.data.status).toBe('ACCEPTED');

      // Collector transitions to IN_PROGRESS
      const progressRes = await request(app)
        .patch(`/api/v1/collections/${createdCollectionId}/status`)
        .set('Authorization', `Bearer ${collectorToken}`)
        .send({ status: 'IN_PROGRESS', etaMinutes: 15, note: 'On the way' });
      expect(progressRes.status).toBe(200);
      expect(progressRes.body.data.status).toBe('IN_PROGRESS');

      // Collector records actual weighing
      const weighRes = await request(app)
        .post(`/api/v1/collections/${createdCollectionId}/weighing`)
        .set('Authorization', `Bearer ${collectorToken}`)
        .send({ stage: 'PICKUP', actualWeight: 245, unit: 'KG', discrepancyNotes: '5kg moisture loss' });
      expect(weighRes.status).toBe(201);
      expect(weighRes.body.data.discrepancyWeight).toBe(-5);

      // Collector submits delivery
      const delivRes = await request(app)
        .post(`/api/v1/collections/${createdCollectionId}/delivery`)
        .set('Authorization', `Bearer ${collectorToken}`)
        .send({
          deliveredQuantity: 245,
          unit: 'KG',
          destinationName: 'EcoRecycle Plant',
          recipientName: 'Test Recycler',
        });
      expect(delivRes.status).toBe(201);

      // Producer confirms delivery
      const confirmRes = await request(app)
        .post(`/api/v1/collections/${createdCollectionId}/confirm-delivery`)
        .set('Authorization', `Bearer ${producerToken}`)
        .send({ confirmedQuantity: 245, notes: 'Verified on scale' });
      expect(confirmRes.status).toBe(200);
      expect(confirmRes.body.data.status).toBe('CONFIRMED');
    });
  });

  describe('5. Transactions, Manual Payment Confirmation & Impact Analytics', () => {
    it('creates a transaction with AWAITING_CONFIRMATION, confirms payment, and issues receipt', async () => {
      const txRes = await request(app)
        .post('/api/v1/transactions')
        .set('Authorization', `Bearer ${recyclerToken}`)
        .send({
          listingId: createdListingId,
          collectionRequestId: createdCollectionId,
          sellerId: producerId,
          collectionFee: 2000,
          transportFee: 1500,
          currency: 'XAF',
          items: [
            { description: 'Sorted PET Bottles', quantity: 245, unit: 'KG', unitPrice: 150 },
          ],
        });
      expect(txRes.status).toBe(201);
      expect(txRes.body.data.paymentStatus).toBe('AWAITING_CONFIRMATION');
      createdTransactionId = txRes.body.data.id;

      // Seller confirms manual payment receipt
      const confirmPay = await request(app)
        .post(`/api/v1/transactions/${createdTransactionId}/confirm-payment`)
        .set('Authorization', `Bearer ${producerToken}`)
        .send({ externalRef: 'MOMO-884211', notes: 'Received via Mobile Money' });
      expect(confirmPay.status).toBe(200);
      expect(confirmPay.body.data.paymentStatus).toBe('CONFIRMED');

      // Retrieve receipt
      const receiptRes = await request(app)
        .get(`/api/v1/transactions/${createdTransactionId}/receipt`)
        .set('Authorization', `Bearer ${producerToken}`);
      expect(receiptRes.status).toBe(200);
      expect(receiptRes.body.data.breakdown.totalAmount).toBe(245 * 150 + 3500);
    });

    it('calculates verified platform impact metrics and monthly trends', async () => {
      const impactRes = await request(app)
        .get('/api/v1/analytics/impact?period=year')
        .set('Authorization', `Bearer ${producerToken}`);
      expect(impactRes.status).toBe(200);
      expect(impactRes.body.data.quantities.totalWasteCollectedKg).toBeGreaterThan(0);
      expect(impactRes.body.data.monthlyTrend.length).toBe(6);
    });
  });
});
