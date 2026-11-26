import { ListingStatus, RequirementStatus } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { haversineDistanceKm, toKg } from '../../shared/utils/helpers';
import { createAndDispatchNotification } from '../../shared/utils/notifier';

interface MatchScoreResult {
  score: number;
  distanceKm: number | null;
  explanations: string[];
}

export function evaluateMatchScore(
  listing: {
    categoryId: string;
    wasteTypeId: string;
    estimatedQuantity: number;
    unit: string;
    city: string;
    latitude: number | null;
    longitude: number | null;
    askingPricePerUnit: number | null;
    isFreeForRecovery: boolean;
    qualityGrade: string | null;
    category: { name: string; requiresAuthorised: boolean };
    wasteType: { name: string };
  },
  requirement: {
    categoryId: string;
    wasteTypeId: string | null;
    minAcceptableQty: number;
    maxAcceptableQty: number | null;
    requiredQuantity: number;
    unit: string;
    preferredCity: string;
    preferredLatitude: number | null;
    preferredLongitude: number | null;
    maxRadiusKm: number | null;
    offeredPricePerUnit: number | null;
    qualityRequirements: string | null;
    organisation?: { isAuthorisedHazardous: boolean; name: string } | null;
  }
): MatchScoreResult | null {
  // Category must match
  if (listing.categoryId !== requirement.categoryId) return null;

  // Specialised / hazardous waste requires an authorised partner
  if (listing.category.requiresAuthorised && !requirement.organisation?.isAuthorisedHazardous) {
    return null;
  }

  let score = 0;
  const explanations: string[] = [];

  // 1. Category & Waste Type Match (40 pts)
  score += 20;
  explanations.push(`Matching waste division: ${listing.category.name}`);

  if (requirement.wasteTypeId && requirement.wasteTypeId === listing.wasteTypeId) {
    score += 20;
    explanations.push(`Exact material type match: ${listing.wasteType.name}`);
  } else if (!requirement.wasteTypeId) {
    score += 12;
    explanations.push(`Receiver accepts any material under ${listing.category.name}`);
  } else {
    // Different explicit waste type requested
    return null;
  }

  // 2. Quantity Compatibility (25 pts)
  const listingKg = toKg(listing.estimatedQuantity, listing.unit);
  const minKg = toKg(requirement.minAcceptableQty, requirement.unit);
  const maxKg = requirement.maxAcceptableQty ? toKg(requirement.maxAcceptableQty, requirement.unit) : null;

  if (listingKg >= minKg && (maxKg === null || listingKg <= maxKg)) {
    score += 25;
    explanations.push(
      `Quantity (${listing.estimatedQuantity} ${listing.unit.toLowerCase()}) fits within required range`
    );
  } else if (listingKg >= minKg * 0.7) {
    score += 12;
    explanations.push(`Partial quantity match (${listing.estimatedQuantity} ${listing.unit.toLowerCase()})`);
  } else {
    score += 3;
  }

  // 3. Geographic Proximity (25 pts)
  const distanceKm = haversineDistanceKm(
    listing.latitude,
    listing.longitude,
    requirement.preferredLatitude,
    requirement.preferredLongitude
  );
  const sameCity =
    listing.city.trim().toLowerCase() === requirement.preferredCity.trim().toLowerCase();

  if (distanceKm !== null) {
    const maxRadius = requirement.maxRadiusKm ?? 50;
    if (distanceKm <= 10) {
      score += 25;
      explanations.push(`Very close proximity (${distanceKm} km away)`);
    } else if (distanceKm <= maxRadius) {
      score += 18;
      explanations.push(`Within preferred service radius (${distanceKm} km / ${maxRadius} km max)`);
    } else if (distanceKm <= maxRadius * 2) {
      score += 8;
      explanations.push(`Regional match (${distanceKm} km away)`);
    }
  } else if (sameCity) {
    score += 22;
    explanations.push(`Same city location: ${listing.city}`);
  } else {
    score += 5;
  }

  // 4. Price / Commercial Compatibility (10 pts)
  if (listing.isFreeForRecovery) {
    score += 10;
    explanations.push('Available free for verified resource recovery');
  } else if (
    listing.askingPricePerUnit != null &&
    requirement.offeredPricePerUnit != null
  ) {
    if (requirement.offeredPricePerUnit >= listing.askingPricePerUnit) {
      score += 10;
      explanations.push(
        `Offered price (${requirement.offeredPricePerUnit}) meets or exceeds asking price (${listing.askingPricePerUnit})`
      );
    } else if (requirement.offeredPricePerUnit >= listing.askingPricePerUnit * 0.8) {
      score += 6;
      explanations.push('Price within 20% negotiation range');
    }
  } else {
    score += 5;
  }

  return {
    score: Math.min(100, Math.round(score * 10) / 10),
    distanceKm,
    explanations,
  };
}

export class MatchingService {
  async computeMatchesForListing(listingId: string) {
    const listing = await prisma.wasteListing.findUnique({
      where: { id: listingId },
      include: { category: true, wasteType: true },
    });
    if (!listing || listing.status !== ListingStatus.AVAILABLE || listing.deletedAt) return [];

    const requirements = await prisma.materialRequirement.findMany({
      where: {
        categoryId: listing.categoryId,
        status: RequirementStatus.ACTIVE,
        deletedAt: null,
        requesterId: { not: listing.producerId },
      },
      include: { organisation: true },
    });

    const results = [];
    for (const req of requirements) {
      const evaluated = evaluateMatchScore(listing, req);
      if (evaluated && evaluated.score >= 50) {
        const op = await prisma.matchingOpportunity.upsert({
          where: { listingId_requirementId: { listingId: listing.id, requirementId: req.id } },
          update: {
            score: evaluated.score,
            distanceKm: evaluated.distanceKm,
            explanations: evaluated.explanations,
          },
          create: {
            listingId: listing.id,
            requirementId: req.id,
            score: evaluated.score,
            distanceKm: evaluated.distanceKm,
            explanations: evaluated.explanations,
          },
        });
        results.push(op);

        if (evaluated.score >= 75) {
          await createAndDispatchNotification({
            userId: req.requesterId,
            type: 'LISTING_MATCH',
            title: `New ${Math.round(evaluated.score)}% waste match`,
            body: `${listing.title} (${listing.estimatedQuantity} ${listing.unit}) in ${listing.city} matches your requirement.`,
            entityType: 'listing',
            entityId: listing.id,
          });
        }
      }
    }
    return results;
  }

  async computeMatchesForRequirement(requirementId: string) {
    const requirement = await prisma.materialRequirement.findUnique({
      where: { id: requirementId },
      include: { organisation: true },
    });
    if (!requirement || requirement.status !== RequirementStatus.ACTIVE || requirement.deletedAt) {
      return [];
    }

    const listings = await prisma.wasteListing.findMany({
      where: {
        categoryId: requirement.categoryId,
        status: ListingStatus.AVAILABLE,
        deletedAt: null,
        producerId: { not: requirement.requesterId },
      },
      include: { category: true, wasteType: true },
    });

    const results = [];
    for (const listing of listings) {
      const evaluated = evaluateMatchScore(listing, requirement);
      if (evaluated && evaluated.score >= 50) {
        const op = await prisma.matchingOpportunity.upsert({
          where: { listingId_requirementId: { listingId: listing.id, requirementId: requirement.id } },
          update: {
            score: evaluated.score,
            distanceKm: evaluated.distanceKm,
            explanations: evaluated.explanations,
          },
          create: {
            listingId: listing.id,
            requirementId: requirement.id,
            score: evaluated.score,
            distanceKm: evaluated.distanceKm,
            explanations: evaluated.explanations,
          },
        });
        results.push(op);
      }
    }
    return results;
  }
}

export const matchingService = new MatchingService();
