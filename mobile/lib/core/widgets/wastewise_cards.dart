import 'package:flutter/material.dart';
import '../../app/theme/wastewise_colors.dart';
import 'wastewise_logo.dart';

/// Exact Bottom Navigation Bar matching the WasteWise reference screenshot:
/// Home | Market | (+) Circular Green FAB | Activity | Profile
class WasteWiseBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCenterAction;
  final String centerTooltip;

  const WasteWiseBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onCenterAction,
    this.centerTooltip = 'List Waste',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: WasteWiseColors.navBarDark,
        border: Border(top: BorderSide(color: WasteWiseColors.forestBorder, width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.home_rounded,
                label: 'Home',
                active: currentIndex == 0,
                onTap: () => onTabSelected(0),
              ),
              _NavItem(
                icon: Icons.storefront_rounded,
                label: 'Market',
                active: currentIndex == 1,
                onTap: () => onTabSelected(1),
              ),
              GestureDetector(
                onTap: onCenterAction,
                child: Tooltip(
                  message: centerTooltip,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: WasteWiseColors.primaryCtaGradient,
                      boxShadow: [
                        BoxShadow(
                          color: WasteWiseColors.leafBright.withValues(alpha: 0.32),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      size: 30,
                      color: WasteWiseColors.midnightForest,
                    ),
                  ),
                ),
              ),
              _NavItem(
                icon: Icons.explore_outlined,
                label: 'Activity',
                active: currentIndex == 2,
                onTap: () => onTabSelected(2),
              ),
              _NavItem(
                icon: Icons.person_outline_rounded,
                label: 'Profile',
                active: currentIndex == 3,
                onTap: () => onTabSelected(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? WasteWiseColors.leafBright : WasteWiseColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 23, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exact 2x2 Category Card from "List Waste" reference screenshot
class WasteCategoryCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const WasteCategoryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? WasteWiseColors.forestCardElevated : WasteWiseColors.forestCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? WasteWiseColors.leafBright : WasteWiseColors.forestBorder,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 36,
              color: selected ? WasteWiseColors.leafBright : WasteWiseColors.sageGreen,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: WasteWiseColors.naturalIvory,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: WasteWiseColors.sageGreen,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exact Marketplace Waste Listing Card matching reference screenshot
class WasteListingCard extends StatelessWidget {
  final String title;
  final String quantityText;
  final String location;
  final String priceLabel;
  final String? imageUrl;
  final String fallbackAsset;
  final bool isBookmarked;
  final VoidCallback onTap;
  final VoidCallback? onBookmark;

  const WasteListingCard({
    super.key,
    required this.title,
    required this.quantityText,
    required this.location,
    required this.priceLabel,
    this.imageUrl,
    this.fallbackAsset = 'assets/images/pet_bottles.jpg',
    this.isBookmarked = false,
    required this.onTap,
    this.onBookmark,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: WasteWiseColors.forestCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: WasteWiseColors.forestBorder),
        ),
        child: Row(
          children: [
            MediaImage(
              url: imageUrl,
              fallbackAsset: fallbackAsset,
              width: 82,
              height: 82,
              borderRadius: BorderRadius.circular(14),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: WasteWiseColors.naturalIvory,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (onBookmark != null)
                        GestureDetector(
                          onTap: onBookmark,
                          child: Icon(
                            isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                            size: 20,
                            color: isBookmarked ? WasteWiseColors.leafBright : WasteWiseColors.sageGreen,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$quantityText  •  $location',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: WasteWiseColors.sageGreen,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    priceLabel,
                    style: TextStyle(
                      color: priceLabel.contains('Compost') || priceLabel.contains('Free')
                          ? WasteWiseColors.leafBright
                          : WasteWiseColors.naturalIvory,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exact Vertical Status Timeline matching "Collection Tracking" reference screenshot
class CollectionTimelineStep {
  final String title;
  final String subtitle;
  final bool isCompleted;
  final bool isCurrent;
  final IconData? currentIcon;

  const CollectionTimelineStep({
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    required this.isCurrent,
    this.currentIcon,
  });
}

class CollectionStatusTimeline extends StatelessWidget {
  final List<CollectionTimelineStep> steps;

  const CollectionStatusTimeline({super.key, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isLast = index == steps.length - 1;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (step.isCompleted || step.isCurrent)
                        ? WasteWiseColors.leafBright
                        : WasteWiseColors.forestCard,
                    border: Border.all(
                      color: (step.isCompleted || step.isCurrent)
                          ? WasteWiseColors.leafStart
                          : WasteWiseColors.forestBorder,
                      width: 2,
                    ),
                  ),
                  child: step.isCurrent
                      ? Icon(
                          step.currentIcon ?? Icons.local_shipping_rounded,
                          size: 18,
                          color: WasteWiseColors.midnightForest,
                        )
                      : step.isCompleted
                          ? const Icon(Icons.check_rounded, size: 19, color: WasteWiseColors.midnightForest)
                          : null,
                ),
                if (!isLast)
                  Container(
                    width: 2.5,
                    height: 44,
                    color: step.isCompleted
                        ? WasteWiseColors.leafBright
                        : WasteWiseColors.forestBorder,
                  ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: TextStyle(
                        color: (step.isCompleted || step.isCurrent)
                            ? WasteWiseColors.naturalIvory
                            : WasteWiseColors.sageGreen.withValues(alpha: 0.7),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      step.subtitle,
                      style: TextStyle(
                        color: step.isCurrent ? WasteWiseColors.leafBright : WasteWiseColors.sageGreen,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// Exact Impact Metric Card matching "Our Impact" 2x2 grid in reference screenshot
class ImpactMetricCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const ImpactMetricCard({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: WasteWiseColors.forestCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WasteWiseColors.forestBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: WasteWiseColors.leafBright, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: WasteWiseColors.naturalIvory,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: WasteWiseColors.sageGreen,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TransactionCard extends StatelessWidget {
  final String code;
  final String title;
  final String counterparty;
  final String amountText;
  final String paymentStatus;
  final String dateText;
  final VoidCallback onTap;

  const TransactionCard({
    super.key,
    required this.code,
    required this.title,
    required this.counterparty,
    required this.amountText,
    required this.paymentStatus,
    required this.dateText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isConfirmed = paymentStatus == 'CONFIRMED';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: WasteWiseColors.forestCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WasteWiseColors.forestBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (isConfirmed ? WasteWiseColors.richEmerald : WasteWiseColors.warningAmber)
                    .withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isConfirmed ? Icons.receipt_long_rounded : Icons.schedule_rounded,
                color: isConfirmed ? WasteWiseColors.leafBright : WasteWiseColors.warningAmber,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$code • $counterparty',
                    style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    dateText,
                    style: const TextStyle(color: WasteWiseColors.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amountText,
                  style: const TextStyle(
                    color: WasteWiseColors.naturalIvory,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isConfirmed ? WasteWiseColors.leafBright : WasteWiseColors.warningAmber)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    paymentStatus.replaceAll('_', ' '),
                    style: TextStyle(
                      color: isConfirmed ? WasteWiseColors.leafBright : WasteWiseColors.warningAmber,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileHeader extends StatelessWidget {
  final String fullName;
  final String email;
  final String roleLabel;
  final String? verificationBadge;

  const ProfileHeader({
    super.key,
    required this.fullName,
    required this.email,
    required this.roleLabel,
    this.verificationBadge,
  });

  @override
  Widget build(BuildContext context) {
    final initials = fullName
        .trim()
        .split(' ')
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: WasteWiseColors.heroCardGradient,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: WasteWiseColors.forestBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: WasteWiseColors.richEmerald,
            child: Text(
              initials.isEmpty ? 'W' : initials,
              style: const TextStyle(
                color: WasteWiseColors.naturalIvory,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  style: const TextStyle(
                    color: WasteWiseColors.naturalIvory,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(email, style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: WasteWiseColors.leafBright.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: WasteWiseColors.leafBright.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        roleLabel,
                        style: const TextStyle(
                          color: WasteWiseColors.leafBright,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (verificationBadge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: WasteWiseColors.forestSurface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: WasteWiseColors.forestBorder),
                        ),
                        child: Text(
                          verificationBadge!,
                          style: const TextStyle(
                            color: WasteWiseColors.naturalIvory,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
