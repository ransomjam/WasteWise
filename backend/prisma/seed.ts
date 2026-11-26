import { PrismaClient, RoleCode, WasteDivision, SourceSeparationBin, MeasurementUnit, OrganisationType, VerificationStatus, ListingStatus, CollectionStatus, RecoveryMethod, ProcessingStatus, TransactionStatus, PaymentStatus, PaymentMethod, ArticleCategory, CampaignStatus } from '@prisma/client';
import bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main() {
  console.log('Seeding WasteWise database...');

  // 1. Roles & Permissions
  const roleDefs: { code: RoleCode; name: string; description: string; isPublic: boolean }[] = [
    {
      code: RoleCode.WASTE_PRODUCER,
      name: 'Waste Producer',
      description: 'Households, businesses, schools, markets, farms generating waste materials',
      isPublic: true,
    },
    {
      code: RoleCode.COLLECTOR,
      name: 'Collector / Transporter',
      description: 'Collects, weighs, and transports waste from producers to receivers',
      isPublic: true,
    },
    {
      code: RoleCode.RECYCLER,
      name: 'Recycler / Manufacturer',
      description: 'Processes recyclable waste into raw materials or new products',
      isPublic: true,
    },
    {
      code: RoleCode.COMPOST_BIOGAS_PRODUCER,
      name: 'Compost / Biogas Producer',
      description: 'Converts organic and agricultural waste into compost or biogas energy',
      isPublic: true,
    },
    {
      code: RoleCode.BUYER,
      name: 'Buyer / Farmer / Artisan',
      description: 'Purchases recovered, recycled, or composted materials',
      isPublic: true,
    },
    {
      code: RoleCode.COMMUNITY_MEMBER,
      name: 'Community Participant',
      description: 'Participates in environmental education, clean-up campaigns, and reporting',
      isPublic: true,
    },
    {
      code: RoleCode.ADMIN,
      name: 'Administrator',
      description: 'Platform governance, verification, dispute resolution, and analytics',
      isPublic: false,
    },
  ];

  const rolesMap = new Map<RoleCode, string>();
  for (const r of roleDefs) {
    const role = await prisma.role.upsert({
      where: { code: r.code },
      update: { name: r.name, description: r.description, isPublic: r.isPublic },
      create: r,
    });
    rolesMap.set(r.code, role.id);
  }

  const permissionCodes = [
    'listings:create', 'listings:read', 'listings:update', 'listings:delete',
    'requirements:create', 'requirements:read', 'requirements:update',
    'collections:create', 'collections:assign', 'collections:update', 'collections:weigh', 'collections:confirm',
    'transactions:create', 'transactions:read', 'transactions:confirm_payment',
    'recovery:create', 'recovery:read',
    'campaigns:join', 'campaigns:manage',
    'admin:access', 'admin:verify_org', 'admin:manage_users', 'admin:reports',
  ];

  for (const code of permissionCodes) {
    await prisma.permission.upsert({
      where: { code },
      update: {},
      create: { code, description: `Permission for ${code}` },
    });
  }

  // 2. Waste Categories (3 Divisions + 3-Bin Source Separation Model)
  const categoryDefs = [
    {
      slug: 'recyclable',
      name: 'Recyclable',
      subtitle: 'Plastic, paper, metal, glass',
      description: 'Bin 1: Dry recyclable solids including plastics, paper, cardboard, aluminium cans, glass bottles, iron and steel.',
      division: WasteDivision.DRY_RECYCLABLE,
      sourceBin: SourceSeparationBin.BIN_1_RECYCLABLE_SOLIDS,
      iconName: 'recycling',
      requiresAuthorised: false,
      sortOrder: 1,
    },
    {
      slug: 'organic',
      name: 'Organic',
      subtitle: 'Food, farm, plant waste',
      description: 'Bin 2: Biodegradable organic and agricultural waste suitable for composting and biogas production.',
      division: WasteDivision.ORGANIC_AGRICULTURAL,
      sourceBin: SourceSeparationBin.BIN_2_ORGANIC_WASTE,
      iconName: 'eco',
      requiresAuthorised: false,
      sortOrder: 2,
    },
    {
      slug: 'residual',
      name: 'Residual',
      subtitle: 'Non-recyclable',
      description: 'Bin 3: Non-recyclable residual waste directed strictly to authorised disposal facilities. Never burn waste.',
      division: WasteDivision.RESIDUAL,
      sourceBin: SourceSeparationBin.BIN_3_RESIDUAL_WASTE,
      iconName: 'delete_outline',
      requiresAuthorised: false,
      sortOrder: 3,
    },
    {
      slug: 'specialised',
      name: 'Specialised',
      subtitle: 'E-waste, hazardous, others',
      description: 'Specialised hazardous materials and electronic waste requiring authorised and licensed handling partners.',
      division: WasteDivision.SPECIALISED,
      sourceBin: SourceSeparationBin.SPECIALISED_AUTHORISED,
      iconName: 'biotech',
      requiresAuthorised: true,
      sortOrder: 4,
    },
  ];

  const categoriesMap = new Map<string, string>();
  for (const c of categoryDefs) {
    const cat = await prisma.wasteCategory.upsert({
      where: { slug: c.slug },
      update: c,
      create: c,
    });
    categoriesMap.set(c.slug, cat.id);
  }

  // 3. Waste Types
  const wasteTypeDefs = [
    // Dry Recyclable
    { slug: 'pet-plastics', categorySlug: 'recyclable', name: 'PET Plastic Bottles', description: 'Clean sorted polyethylene terephthalate bottles', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 150, isHazardous: false },
    { slug: 'hdpe-plastics', categorySlug: 'recyclable', name: 'HDPE Plastics', description: 'High-density plastic containers, crates and jerrycans', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 180, isHazardous: false },
    { slug: 'paper-cardboard', categorySlug: 'recyclable', name: 'Cardboard & Paper', description: 'Corrugated boxes, kraft paper, office paper', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 80, isHazardous: false },
    { slug: 'aluminium-cans', categorySlug: 'recyclable', name: 'Aluminium Cans', description: 'Beverage cans and clean aluminium scrap', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 650, isHazardous: false },
    { slug: 'glass-bottles', categorySlug: 'recyclable', name: 'Glass Bottles', description: 'Clear, green and amber glass bottles', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 60, isHazardous: false },
    { slug: 'iron-steel', categorySlug: 'recyclable', name: 'Iron & Steel Scrap', description: 'Ferrous metal scrap and structural steel offcuts', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 220, isHazardous: false },
    // Organic
    { slug: 'food-waste', categorySlug: 'organic', name: 'Food Waste (Organic)', description: 'Market, restaurant and household biodegradable food scraps', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 35, isHazardous: false },
    { slug: 'agricultural-residues', categorySlug: 'organic', name: 'Agricultural Residues', description: 'Crop stalks, husks, cocoa pods, plantain peels', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 25, isHazardous: false },
    { slug: 'animal-farm-waste', categorySlug: 'organic', name: 'Animal Farm Waste', description: 'Poultry litter and livestock manure for biogas & compost', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 30, isHazardous: false },
    // Residual
    { slug: 'non-recyclable-residual', categorySlug: 'residual', name: 'Authorised Residual Waste', description: 'Non-recoverable solid waste for authorised landfill transfer only (no burning)', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 0, isHazardous: false },
    // Specialised
    { slug: 'electronic-waste', categorySlug: 'specialised', name: 'Electronic Waste (E-Waste)', description: 'Discarded phones, circuit boards, laptops, appliances', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 400, isHazardous: true },
    { slug: 'hazardous-materials', categorySlug: 'specialised', name: 'Hazardous Materials', description: 'Used batteries, chemicals, oils requiring licensed handlers', defaultUnit: MeasurementUnit.KG, indicativePricePerUnit: 0, isHazardous: true },
  ];

  const typesMap = new Map<string, string>();
  for (const t of wasteTypeDefs) {
    const wt = await prisma.wasteType.upsert({
      where: { slug: t.slug },
      update: {
        name: t.name,
        description: t.description,
        defaultUnit: t.defaultUnit,
        indicativePricePerUnit: t.indicativePricePerUnit,
        isHazardous: t.isHazardous,
      },
      create: {
        slug: t.slug,
        categoryId: categoriesMap.get(t.categorySlug)!,
        name: t.name,
        description: t.description,
        defaultUnit: t.defaultUnit,
        indicativePricePerUnit: t.indicativePricePerUnit,
        isHazardous: t.isHazardous,
      },
    });
    typesMap.set(t.slug, wt.id);
  }

  // 4. Demo Users across all roles
  const defaultPassword = await bcrypt.hash('WasteWise!2026', 12);
  const adminPassword = await bcrypt.hash(process.env.ADMIN_BOOTSTRAP_PASSWORD || 'AdminWasteWise!2026', 12);

  async function upsertUser(data: {
    email: string;
    phone: string;
    fullName: string;
    role: RoleCode;
    producerSubType?: string;
    passwordHash?: string;
  }) {
    const user = await prisma.user.upsert({
      where: { email: data.email },
      update: { fullName: data.fullName, phone: data.phone, producerSubType: data.producerSubType },
      create: {
        email: data.email,
        phone: data.phone,
        fullName: data.fullName,
        passwordHash: data.passwordHash ?? defaultPassword,
        producerSubType: data.producerSubType,
        emailVerified: true,
        phoneVerified: true,
      },
    });
    await prisma.userRole.upsert({
      where: { userId_roleId: { userId: user.id, roleId: rolesMap.get(data.role)! } },
      update: { isPrimary: true },
      create: { userId: user.id, roleId: rolesMap.get(data.role)!, isPrimary: true },
    });
    return user;
  }

  const producer = await upsertUser({
    email: 'jam@wastewise.app',
    phone: '+237680123456',
    fullName: 'Jam Ransom',
    role: RoleCode.WASTE_PRODUCER,
    producerSubType: 'Business',
  });

  const collector = await upsertUser({
    email: 'collector@wastewise.app',
    phone: '+237677234567',
    fullName: 'Samuel Ndi',
    role: RoleCode.COLLECTOR,
  });

  const recycler = await upsertUser({
    email: 'recycler@wastewise.app',
    phone: '+237699345678',
    fullName: 'Amina Bello',
    role: RoleCode.RECYCLER,
  });

  const compostProducer = await upsertUser({
    email: 'compost@wastewise.app',
    phone: '+237670456789',
    fullName: 'Dr. Paul Fru',
    role: RoleCode.COMPOST_BIOGAS_PRODUCER,
  });

  const buyer = await upsertUser({
    email: 'buyer@wastewise.app',
    phone: '+237655567890',
    fullName: 'Grace Tanyi',
    role: RoleCode.BUYER,
  });

  const communityMember = await upsertUser({
    email: 'community@wastewise.app',
    phone: '+237681678901',
    fullName: 'Nadia Fon',
    role: RoleCode.COMMUNITY_MEMBER,
  });

  const admin = await upsertUser({
    email: process.env.ADMIN_BOOTSTRAP_EMAIL || 'admin@wastewise.app',
    phone: '+237690000001',
    fullName: 'WasteWise Administrator',
    role: RoleCode.ADMIN,
    passwordHash: adminPassword,
  });

  // 5. Organisations
  async function ensureOrg(name: string, type: OrganisationType, ownerId: string, acceptedCategories: string[], isAuthorisedHazardous = false) {
    let org = await prisma.organisation.findFirst({ where: { name } });
    if (!org) {
      org = await prisma.organisation.create({
        data: {
          name,
          type,
          verificationStatus: VerificationStatus.VERIFIED,
          acceptedCategories,
          isAuthorisedHazardous,
          minCapacityKg: 50,
          maxCapacityKg: 25000,
          description: `Verified ${name} operating in the WasteWise circular recovery network.`,
          members: {
            create: { userId: ownerId, memberRole: 'OWNER' },
          },
        },
      });
    }
    return org;
  }

  const collectorOrg = await ensureOrg('EcoCollect Services', OrganisationType.COLLECTOR_COMPANY, collector.id, ['recyclable', 'organic', 'residual', 'specialised'], true);
  const recyclerOrg = await ensureOrg('GreenLoop Recycling Ltd', OrganisationType.RECYCLER_MANUFACTURER, recycler.id, ['recyclable']);
  const compostOrg = await ensureOrg('BioFertile Compost & Biogas', OrganisationType.COMPOST_PRODUCER, compostProducer.id, ['organic']);
  await ensureOrg('AgriCare Highlands Farm', OrganisationType.FARM_BUYER, buyer.id, ['organic', 'recyclable']);

  // 6. Waste Listings (matching reference screenshot!)
  const listingCount = await prisma.wasteListing.count();
  let petListingId: string;
  let organicListingId: string;
  let cardboardListingId: string;

  if (listingCount === 0) {
    const petListing = await prisma.wasteListing.create({
      data: {
        listingCode: 'WWL-2026-1001',
        producerId: producer.id,
        categoryId: categoriesMap.get('recyclable')!,
        wasteTypeId: typesMap.get('pet-plastics')!,
        title: 'PET Plastic Bottles',
        description: 'Clean, cap-separated and rinsed clear PET beverage bottles collected from Bambili campus hubs. Ready for baling and pelletizing.',
        estimatedQuantity: 300,
        unit: MeasurementUnit.KG,
        qualityGrade: 'Clean / Sorted',
        askingPricePerUnit: 150,
        currency: 'XAF',
        locationName: 'Bambili, Tubah',
        city: 'Bambili',
        latitude: 6.0085,
        longitude: 10.2582,
        status: ListingStatus.AVAILABLE,
        images: {
          create: {
            url: 'asset://pet_bottles',
            caption: 'Sorted PET bottles ready for collection',
            isPrimary: true,
          },
        },
      },
    });
    petListingId = petListing.id;

    const organicListing = await prisma.wasteListing.create({
      data: {
        listingCode: 'WWL-2026-1002',
        producerId: producer.id,
        categoryId: categoriesMap.get('organic')!,
        wasteTypeId: typesMap.get('food-waste')!,
        title: 'Food Waste (Organic)',
        description: 'Fresh source-separated vegetable trimmings, fruit peels, and market produce waste ideal for composting or anaerobic biogas digestion.',
        estimatedQuantity: 500,
        unit: MeasurementUnit.KG,
        qualityGrade: 'Fresh Organic',
        askingPricePerUnit: 0,
        isFreeForRecovery: true,
        currency: 'XAF',
        locationName: 'Mfoundi Market, Yaoundé',
        city: 'Yaoundé',
        latitude: 3.848,
        longitude: 11.5021,
        status: ListingStatus.AVAILABLE,
        images: {
          create: {
            url: 'asset://organic_waste',
            caption: 'Fresh market organic waste',
            isPrimary: true,
          },
        },
      },
    });
    organicListingId = organicListing.id;

    const cardboardListing = await prisma.wasteListing.create({
      data: {
        listingCode: 'WWL-2026-1003',
        producerId: producer.id,
        categoryId: categoriesMap.get('recyclable')!,
        wasteTypeId: typesMap.get('paper-cardboard')!,
        title: 'Cardboard & Paper',
        description: 'Dry, flattened corrugated shipping cartons and clean kraft paper bundles from commercial warehouses in Bamenda.',
        estimatedQuantity: 200,
        unit: MeasurementUnit.KG,
        qualityGrade: 'Dry / Bundled',
        askingPricePerUnit: 80,
        currency: 'XAF',
        locationName: 'Commercial Ave, Bamenda',
        city: 'Bamenda',
        latitude: 5.9631,
        longitude: 10.1591,
        status: ListingStatus.AVAILABLE,
        images: {
          create: {
            url: 'asset://cardboard_paper',
            caption: 'Bundled corrugated cardboard',
            isPrimary: true,
          },
        },
      },
    });
    cardboardListingId = cardboardListing.id;

    // 7. Material Requirements
    const petReq = await prisma.materialRequirement.create({
      data: {
        requesterId: recycler.id,
        organisationId: recyclerOrg.id,
        categoryId: categoriesMap.get('recyclable')!,
        wasteTypeId: typesMap.get('pet-plastics')!,
        title: 'Clean PET Bottles for Flake Processing',
        description: 'Weekly supply of clear and light-blue PET bottles needed for food-grade and textile rPET flake production.',
        requiredQuantity: 1500,
        minAcceptableQty: 100,
        maxAcceptableQty: 5000,
        unit: MeasurementUnit.KG,
        offeredPricePerUnit: 155,
        currency: 'XAF',
        preferredCity: 'Bambili',
        preferredLatitude: 5.995,
        preferredLongitude: 10.24,
        maxRadiusKm: 60,
        qualityRequirements: 'Labels removed or clean rinsed preferred',
      },
    });

    const orgReq = await prisma.materialRequirement.create({
      data: {
        requesterId: compostProducer.id,
        organisationId: compostOrg.id,
        categoryId: categoriesMap.get('organic')!,
        wasteTypeId: typesMap.get('food-waste')!,
        title: 'Organic Market & Farm Waste for Biogas',
        description: 'Seeking daily organic produce and agricultural residue deliveries for community biogas digester and organic fertiliser plant.',
        requiredQuantity: 2000,
        minAcceptableQty: 150,
        maxAcceptableQty: 4000,
        unit: MeasurementUnit.KG,
        offeredPricePerUnit: 30,
        currency: 'XAF',
        preferredCity: 'Yaoundé',
        preferredLatitude: 3.86,
        preferredLongitude: 11.51,
        maxRadiusKm: 40,
        qualityRequirements: 'Zero plastic contamination (Bin 2 source separated)',
      },
    });

    // Matching Opportunities
    await prisma.matchingOpportunity.createMany({
      data: [
        {
          listingId: petListingId,
          requirementId: petReq.id,
          score: 94.5,
          distanceKm: 2.5,
          explanations: [
            'Exact material type match: PET Plastic Bottles',
            'Quantity (300 kg) fits within accepted range (100 - 5000 kg)',
            'Within 2.5 km of preferred hub (Bambili)',
            'Offered price (XAF 155/kg) meets or exceeds asking price',
          ],
        },
        {
          listingId: organicListingId,
          requirementId: orgReq.id,
          score: 92.0,
          distanceKm: 1.6,
          explanations: [
            'Exact material type match: Food Waste (Organic)',
            'Quantity (500 kg) fits within accepted range (150 - 4000 kg)',
            'Same city proximity: Yaoundé (1.6 km)',
          ],
        },
      ],
    });

    // 8. Active Collection Request matching reference screenshot (WWC-2026-0458)
    const activeCollection = await prisma.collectionRequest.create({
      data: {
        collectionCode: 'WWC-2026-0458',
        listingId: petListingId,
        producerId: producer.id,
        collectorId: collector.id,
        receiverId: recycler.id,
        receivingOrganisationId: recyclerOrg.id,
        pickupLocationText: 'Bambili, Tubah',
        deliveryLocationText: 'GreenLoop Recycling Facility, Bamenda',
        scheduledDate: new Date('2026-11-28T09:00:00Z'),
        preferredTimeWindow: '9:00 AM - 12:00 PM',
        estimatedQuantity: 300,
        unit: MeasurementUnit.KG,
        etaMinutes: 20,
        status: CollectionStatus.IN_PROGRESS,
        assignments: {
          create: {
            collectorId: collector.id,
            status: 'ACCEPTED',
            notes: 'Assigned EcoCollect truck #04',
            respondedAt: new Date(),
          },
        },
        statusHistory: {
          createMany: {
            data: [
              { toStatus: CollectionStatus.REQUESTED, changedById: producer.id, note: 'Request created by Jam Ransom', createdAt: new Date('2026-11-26T09:24:00Z') },
              { fromStatus: CollectionStatus.REQUESTED, toStatus: CollectionStatus.ASSIGNED, changedById: collector.id, note: 'EcoCollect Services assigned', createdAt: new Date('2026-11-26T09:40:00Z') },
              { fromStatus: CollectionStatus.ASSIGNED, toStatus: CollectionStatus.IN_PROGRESS, changedById: collector.id, note: 'Collector on the way — ETA 20 min', createdAt: new Date('2026-11-26T10:05:00Z') },
            ],
          },
        },
      },
    });

    // Completed Historical Collections + Verified Recovery Records for realistic Impact Metrics (no double-counting!)
    const completedRecyclableCol = await prisma.collectionRequest.create({
      data: {
        collectionCode: 'WWC-2026-0412',
        listingId: cardboardListingId,
        producerId: producer.id,
        collectorId: collector.id,
        receiverId: recycler.id,
        receivingOrganisationId: recyclerOrg.id,
        pickupLocationText: 'Commercial Ave, Bamenda',
        deliveryLocationText: 'GreenLoop Recycling Facility',
        scheduledDate: new Date('2026-11-10T09:00:00Z'),
        preferredTimeWindow: '9:00 AM - 12:00 PM',
        estimatedQuantity: 420,
        actualCollectedQty: 420,
        deliveredQuantity: 420,
        unit: MeasurementUnit.KG,
        status: CollectionStatus.CONFIRMED,
        collectedAt: new Date('2026-11-10T10:30:00Z'),
        deliveredAt: new Date('2026-11-10T13:15:00Z'),
        confirmedAt: new Date('2026-11-10T14:00:00Z'),
        weighingRecords: {
          create: {
            stage: 'PICKUP',
            estimatedWeight: 420,
            actualWeight: 420,
            unit: MeasurementUnit.KG,
            weighedById: collector.id,
            verifiedById: recycler.id,
            isVerified: true,
          },
        },
        deliveryRecord: {
          create: {
            deliveredQuantity: 420,
            unit: MeasurementUnit.KG,
            destinationName: 'GreenLoop Recycling Facility',
            recipientName: 'Amina Bello',
            confirmedById: recycler.id,
            isConfirmed: true,
            confirmedAt: new Date('2026-11-10T14:00:00Z'),
          },
        },
      },
    });

    // Historical verified recovery records spanning Jan - Jun (so Impact bar chart has rich real data!)
    const monthlyRecoverySeeds = [
      { month: '2026-01-15', orgId: recyclerOrg.id, catSlug: 'recyclable', method: RecoveryMethod.RECYCLING, inputKg: 2100, outputKg: 1950, product: 'rPET Flakes & Pulp' },
      { month: '2026-02-18', orgId: recyclerOrg.id, catSlug: 'recyclable', method: RecoveryMethod.RECYCLING, inputKg: 2800, outputKg: 2620, product: 'Recycled Cardboard Bales' },
      { month: '2026-03-14', orgId: recyclerOrg.id, catSlug: 'recyclable', method: RecoveryMethod.RECYCLING, inputKg: 3500, outputKg: 3320, product: 'HDPE Pellets & Aluminium Ingots' },
      { month: '2026-04-20', orgId: compostOrg.id, catSlug: 'organic', method: RecoveryMethod.COMPOSTING, inputKg: 2600, outputKg: 1850, product: 'Organic Agricultural Compost' },
      { month: '2026-05-19', orgId: recyclerOrg.id, catSlug: 'recyclable', method: RecoveryMethod.RECYCLING, inputKg: 4800, outputKg: 4510, product: 'Sorted PET & Steel Recovery' },
      { month: '2026-06-12', orgId: compostOrg.id, catSlug: 'organic', method: RecoveryMethod.BIOGAS_PRODUCTION, inputKg: 3300, outputKg: 2900, product: 'Biogas & Bio-Slurry' },
      { month: '2026-06-22', orgId: recyclerOrg.id, catSlug: 'recyclable', method: RecoveryMethod.RECYCLING, inputKg: 5200, outputKg: 4900, product: 'Industrial Recycled Materials' },
      { month: '2026-06-25', orgId: collectorOrg.id, catSlug: 'residual', method: RecoveryMethod.AUTHORISED_DISPOSAL, inputKg: 1200, outputKg: 1200, product: 'Authorised Sanitary Transfer' },
    ];

    for (const r of monthlyRecoverySeeds) {
      await prisma.resourceRecoveryRecord.create({
        data: {
          collectionRequestId: r.month === '2026-06-22' ? completedRecyclableCol.id : undefined,
          organisationId: r.orgId,
          categoryId: categoriesMap.get(r.catSlug)!,
          recordedById: r.orgId === compostOrg.id ? compostProducer.id : recycler.id,
          recoveryMethod: r.method,
          processingStatus: ProcessingStatus.COMPLETED,
          inputQuantityKg: r.inputKg,
          outputQuantityKg: r.outputKg,
          outputProductName: r.product,
          recoveryDate: new Date(r.month),
        },
      });
    }

    // Confirmed Transaction for Producer Dashboard Earnings (XAF 24,000)
    await prisma.transaction.create({
      data: {
        transactionCode: 'WWT-2026-0092',
        listingId: cardboardListingId,
        collectionRequestId: completedRecyclableCol.id,
        sellerId: producer.id,
        buyerId: recycler.id,
        collectorId: collector.id,
        materialSubtotal: 24000,
        collectionFee: 2500,
        transportFee: 1500,
        platformFee: 0,
        totalAmount: 28000,
        currency: 'XAF',
        status: TransactionStatus.COMPLETED,
        paymentStatus: PaymentStatus.CONFIRMED,
        completedAt: new Date('2026-11-11T10:00:00Z'),
        items: {
          create: {
            description: 'Sorted Recyclables Batch (PET & Cardboard)',
            quantity: 420,
            unit: MeasurementUnit.KG,
            unitPrice: 57.14,
            lineTotal: 24000,
          },
        },
        payments: {
          create: {
            amount: 28000,
            currency: 'XAF',
            provider: 'MANUAL',
            method: PaymentMethod.MOBILE_MONEY,
            status: PaymentStatus.CONFIRMED,
            receiptNumber: 'RCP-2026-0092',
            confirmedById: recycler.id,
            confirmedAt: new Date('2026-11-11T10:00:00Z'),
            notes: 'Verified receipt confirmation by GreenLoop Recycling Ltd',
          },
        },
      },
    });

    // Notification for Producer
    await prisma.notification.createMany({
      data: [
        {
          userId: producer.id,
          type: 'COLLECTION_UPDATE',
          title: 'Collector on the way',
          body: 'EcoCollect Services is en route for Collection WWC-2026-0458 (ETA: 20 min).',
          entityType: 'collection',
          entityId: activeCollection.id,
        },
        {
          userId: producer.id,
          type: 'LISTING_MATCH',
          title: 'New high-score match (95%)',
          body: 'GreenLoop Recycling Ltd matches your PET Plastic Bottles listing at XAF 155/kg.',
          entityType: 'listing',
          entityId: petListingId,
        },
      ],
    });
  }

  // 9. Educational Articles (matching reference screenshot!)
  const articleSeeds = [
    {
      slug: 'the-3-bin-source-separation-model',
      title: 'The 3-Bin Source Separation Model',
      summary: 'Master source separation using Bin 1 (Recyclables), Bin 2 (Organic), and Bin 3 (Residual) to maximise recovery value and eliminate waste burning.',
      content: `Source separation is the cornerstone of a clean circular economy. When materials are mixed together, recyclable plastics and paper become contaminated by wet organic waste, destroying their economic value.\n\n### Bin 1: Recyclable Solids (Green)\nPlace clean, dry plastics (PET, HDPE), cardboard, paper, aluminium cans, glass bottles, and scrap metals here. Rinsing containers briefly increases their market value with recyclers.\n\n### Bin 2: Organic Waste (Yellow/Brown)\nPlace food scraps, fruit and vegetable peels, garden trimmings, agricultural residues, and biodegradable farm waste here. These feed local compost producers and clean biogas digesters.\n\n### Bin 3: Residual Waste (Charcoal/Black)\nOnly non-recyclable, non-compostable residues belong here. Always route Bin 3 to authorised disposal facilities. **Never burn residual waste** — open burning releases toxic dioxins and fine particulate pollution.\n\n### Specialised & Hazardous Materials\nElectronic waste, batteries, medical items, and chemical containers must be kept separate and handed over only to WasteWise-verified authorised handlers.`,
      category: ArticleCategory.SORTING,
      coverImageUrl: 'asset://sorting_bins_team',
      readTimeMinutes: 5,
      isFeatured: true,
    },
    {
      slug: 'types-of-waste-and-their-uses',
      title: 'Types of Waste and Their Uses',
      summary: 'Discover how discarded plastics, metals, paper, and organic residues transform into valuable industrial and agricultural products.',
      content: `Every discarded material holds secondary resource potential when properly sorted and connected to the right recovery partner.\n\n- **PET Plastic Bottles**: Crushed into rPET flakes and spun into packaging, fibres, and durable construction paving blocks.\n- **Cardboard & Paper**: Re-pulped into recycled packaging boxes and moulded fibre egg trays.\n- **Aluminium & Steel**: Remelted infinitely with up to 95% less energy than mining virgin ore.\n- **Organic & Farm Residues**: Transformed into nutrient-rich agricultural compost and renewable cooking biogas.`,
      category: ArticleCategory.RECYCLING,
      coverImageUrl: 'asset://wastewise_team',
      readTimeMinutes: 5,
      isFeatured: false,
    },
    {
      slug: 'composting-organic-waste',
      title: 'Composting Organic Waste',
      summary: 'A practical step-by-step guide to turning food scraps and agricultural residues into fertile organic compost.',
      content: `Over 50% of municipal waste in growing cities is biodegradable organic matter. Instead of rotting in landfills and emitting methane, organic waste can regenerate local farmland.\n\n1. **Balance Greens & Browns**: Mix nitrogen-rich kitchen scraps (greens) with carbon-rich dry leaves, sawdust, or shredded cardboard (browns).\n2. **Keep Aerated & Moist**: Turn the pile weekly and maintain damp sponge moisture.\n3. **Partner via WasteWise**: Households and markets with large volumes can list organic waste directly on WasteWise for verified compost and biogas producers to collect.`,
      category: ArticleCategory.COMPOST,
      coverImageUrl: 'asset://organic_waste',
      readTimeMinutes: 4,
      isFeatured: false,
    },
    {
      slug: 'safe-handling-of-ewaste-and-hazardous-materials',
      title: 'Safe Handling of E-Waste & Hazardous Materials',
      summary: 'Why batteries, electronics, and chemicals require licensed recovery partners instead of standard bins.',
      content: `Electronic devices contain both valuable recoverable metals (copper, gold, cobalt) and hazardous substances (lead, mercury, cadmium).\n\nAlways select the **Specialised** waste division on WasteWise so your listing is routed exclusively to authorised, verified handlers equipped for safe dismantling and recovery.`,
      category: ArticleCategory.HAZARDOUS_SAFETY,
      coverImageUrl: 'asset://pet_bottles',
      readTimeMinutes: 4,
      isFeatured: false,
    },
  ];

  for (const a of articleSeeds) {
    await prisma.educationalArticle.upsert({
      where: { slug: a.slug },
      update: a,
      create: { ...a, authorId: admin.id },
    });
  }

  // 10. Community Campaigns
  const campaignSeeds = [
    {
      slug: 'bambili-zero-waste-market-day',
      title: 'Bambili Zero-Waste Market Clean-Up',
      description: 'Join local youth volunteers, market vendors, and EcoCollect Services to sort plastics and divert organic market waste into community compost.',
      location: 'Bambili Main Market, Tubah',
      city: 'Bambili',
      coverImageUrl: 'asset://sorting_bins_team',
      startDate: new Date('2026-12-05T08:00:00Z'),
      endDate: new Date('2026-12-05T14:00:00Z'),
      targetWasteKg: 1500,
      collectedWasteKg: 480,
      maxParticipants: 120,
      status: CampaignStatus.ACTIVE,
      createdById: communityMember.id,
    },
    {
      slug: 'bamenda-clean-stream-recovery',
      title: 'Bamenda Clean Stream & Plastic Recovery Drive',
      description: 'Community-led shoreline clean-up recovering PET bottles and aluminium cans directly for GreenLoop Recycling.',
      location: 'Mezam Stream Corridor, Bamenda',
      city: 'Bamenda',
      coverImageUrl: 'asset://wastewise_team',
      startDate: new Date('2026-12-12T07:30:00Z'),
      endDate: new Date('2026-12-12T13:00:00Z'),
      targetWasteKg: 2000,
      collectedWasteKg: 0,
      maxParticipants: 150,
      status: CampaignStatus.UPCOMING,
      createdById: communityMember.id,
    },
  ];

  for (const camp of campaignSeeds) {
    await prisma.campaign.upsert({
      where: { slug: camp.slug },
      update: camp,
      create: camp,
    });
  }

  console.log('WasteWise database seeded successfully!');
}

main()
  .catch((e) => {
    console.error('Seed error:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
