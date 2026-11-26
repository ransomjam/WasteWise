import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../authentication/presentation/auth_provider.dart';

final dashboardDataProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/analytics/dashboard');
  return resp['data'] as Map<String, dynamic>;
});

/// Exact Screen 6 from reference screenshot: Home Dashboard (role-adapted for all stakeholders)
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final String _selectedPeriod = 'This Month';

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final dashAsync = ref.watch(dashboardDataProvider);
    final currencyFmt = NumberFormat('#,##0');

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      body: WasteWiseBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: WasteWiseColors.leafBright,
            backgroundColor: WasteWiseColors.forestCard,
            onRefresh: () async => ref.invalidate(dashboardDataProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              children: [
                // Top Greeting Bar (exact screenshot match)
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => context.go('/profile'),
                      child: CircleAvatar(
                        radius: 21,
                        backgroundColor: WasteWiseColors.richEmerald,
                        child: Text(
                          (user?.firstName.isNotEmpty == true ? user!.firstName[0] : 'W').toUpperCase(),
                          style: const TextStyle(
                            color: WasteWiseColors.naturalIvory,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Good morning,',
                            style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
                          ),
                          Text(
                            user?.firstName ?? 'Member',
                            style: const TextStyle(
                              color: WasteWiseColors.naturalIvory,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => context.push('/impact'),
                      tooltip: 'Our Impact',
                      icon: const Icon(Icons.bar_chart_rounded, color: WasteWiseColors.leafBright),
                    ),
                    Stack(
                      children: [
                        IconButton(
                          onPressed: () => context.push('/notifications'),
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: WasteWiseColors.naturalIvory,
                            size: 26,
                          ),
                        ),
                        dashAsync.maybeWhen(
                          data: (d) {
                            final unread = (d['metrics']?['unreadNotifications'] as num?)?.toInt() ?? 0;
                            if (unread == 0) return const SizedBox.shrink();
                            return Positioned(
                              right: 10,
                              top: 10,
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: WasteWiseColors.leafBright,
                                ),
                              ),
                            );
                          },
                          orElse: () => const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Hero Banner Card (exact match to screenshot: Turn your waste into value + dewy leaf)
                GestureDetector(
                  onTap: () {
                    if (user?.isCollector == true) {
                      context.go('/activity');
                    } else if (user?.isRecycler == true || user?.isCompostProducer == true) {
                      context.go('/market');
                    } else {
                      context.push('/list-waste');
                    }
                  },
                  child: Container(
                    height: 150,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: WasteWiseColors.heroCardGradient,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: WasteWiseColors.forestBorder),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -18,
                          bottom: -24,
                          width: 170,
                          height: 120,
                          child: Opacity(
                            opacity: 0.45,
                            child: Image.asset('assets/images/dewy_leaf.png', fit: BoxFit.contain),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _heroTitle(user?.primaryRole),
                                      style: const TextStyle(
                                        color: WasteWiseColors.naturalIvory,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        height: 1.18,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Icon(Icons.recycling_rounded, color: WasteWiseColors.naturalIvory, size: 32),
                                ],
                              ),
                              const Spacer(),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _heroSubtitle(user?.primaryRole),
                                      style: const TextStyle(
                                        color: WasteWiseColors.sageGreen,
                                        fontSize: 13.5,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: WasteWiseColors.primaryCtaGradient,
                                    ),
                                    child: const Icon(
                                      Icons.chevron_right_rounded,
                                      color: WasteWiseColors.midnightForest,
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // 4 Quick Action Square Tiles (exact screenshot row)
                Row(
                  children: _quickActionsForRole(context, user?.primaryRole),
                ),
                const SizedBox(height: 20),

                // Your Impact Card (exact match to screenshot)
                dashAsync.when(
                  loading: () => const LoadingState(message: 'Loading live impact...'),
                  error: (e, _) => ErrorState(
                    message: e.toString(),
                    onRetry: () => ref.invalidate(dashboardDataProvider),
                  ),
                  data: (data) {
                    final metrics = (data['metrics'] as Map<String, dynamic>?) ?? {};
                    final recoveredKg = (metrics['wasteRecoveredKg'] as num?)?.toDouble() ?? 0;
                    final earnings = (metrics['totalEarnings'] as num?)?.toDouble() ?? 0;
                    final currency = (metrics['currency'] as String?) ?? 'XAF';
                    final matches = (data['matchingOpportunities'] as List<dynamic>?) ?? [];
                    final recentCols = (data['recentCollections'] as List<dynamic>?) ?? [];

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: WasteWiseColors.forestCard,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: WasteWiseColors.forestBorder),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Your Impact',
                                    style: TextStyle(
                                      color: WasteWiseColors.naturalIvory,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => context.push('/impact'),
                                    child: Row(
                                      children: [
                                        Text(
                                          _selectedPeriod,
                                          style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                                        ),
                                        const Icon(Icons.keyboard_arrow_down_rounded, color: WasteWiseColors.sageGreen, size: 18),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MiniImpactTile(
                                      icon: Icons.eco_rounded,
                                      value: '${recoveredKg.toStringAsFixed(0)} kg',
                                      label: 'Waste Recovered',
                                      onTap: () => context.push('/impact'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _MiniImpactTile(
                                      icon: Icons.payments_outlined,
                                      value: '$currency ${currencyFmt.format(earnings)}',
                                      label: 'Total Earnings',
                                      onTap: () => context.push('/transactions'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Compact Status Strip
                        Row(
                          children: [
                            Expanded(
                              child: _SmallStatChip(
                                label: 'Active Listings',
                                value: '${metrics['activeListings'] ?? 0}',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SmallStatChip(
                                label: 'Pending Pickups',
                                value: '${metrics['pendingCollections'] ?? 0}',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SmallStatChip(
                                label: 'Completed',
                                value: '${metrics['completedCollections'] ?? 0}',
                              ),
                            ),
                          ],
                        ),

                        // Matching Opportunities
                        if (matches.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          SectionHeader(
                            title: 'Matching Opportunities',
                            actionLabel: 'See all',
                            onAction: () => context.push('/matching'),
                          ),
                          const SizedBox(height: 12),
                          ...matches.take(3).map((m) {
                            final map = m as Map<String, dynamic>;
                            final score = (map['score'] as num?)?.round() ?? 0;
                            final listing = (map['listing'] as Map<String, dynamic>?) ?? {};
                            final req = (map['requirement'] as Map<String, dynamic>?) ?? {};
                            final orgName = (req['organisation']?['name'] as String?) ?? 'Verified Receiver';
                            return GestureDetector(
                              onTap: () => context.push('/matching'),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: WasteWiseColors.forestCard,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: WasteWiseColors.forestBorder),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: WasteWiseColors.leafBright.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '$score%',
                                        style: const TextStyle(
                                          color: WasteWiseColors.leafBright,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            orgName,
                                            style: const TextStyle(
                                              color: WasteWiseColors.naturalIvory,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Matches ${listing['title'] ?? 'your listing'} • ${listing['city'] ?? ''}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, color: WasteWiseColors.sageGreen),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],

                        // Recent Collections
                        if (recentCols.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          SectionHeader(
                            title: 'Active Collections',
                            actionLabel: 'Track all',
                            onAction: () => context.go('/activity'),
                          ),
                          const SizedBox(height: 12),
                          ...recentCols.take(3).map((c) {
                            final col = c as Map<String, dynamic>;
                            return GestureDetector(
                              onTap: () => context.push('/collections/${col['id']}'),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: WasteWiseColors.forestCard,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: WasteWiseColors.forestBorder),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.local_shipping_outlined, color: WasteWiseColors.leafBright),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (col['listing']?['title'] as String?) ?? 'Waste Collection',
                                            style: const TextStyle(
                                              color: WasteWiseColors.naturalIvory,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${col['collectionCode']} • ${(col['status'] as String? ?? '').replaceAll('_', ' ')}',
                                            style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, color: WasteWiseColors.sageGreen),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _heroTitle(String? role) {
    switch (role) {
      case 'COLLECTOR':
        return 'Collect, weigh\nand deliver value';
      case 'RECYCLER':
        return 'Source sorted\nrecyclables fast';
      case 'COMPOST_BIOGAS_PRODUCER':
        return 'Turn organic waste\ninto clean energy';
      case 'BUYER':
        return 'Discover quality\nrecovered materials';
      case 'COMMUNITY_MEMBER':
        return 'Build a cleaner\ngreener community';
      default:
        return 'Turn your\nwaste into value';
    }
  }

  String _heroSubtitle(String? role) {
    switch (role) {
      case 'COLLECTOR':
        return 'Accept nearby jobs, weigh &\nearn per verified delivery.';
      case 'RECYCLER':
        return 'Publish material needs and\nmatch with verified producers.';
      case 'COMPOST_BIOGAS_PRODUCER':
        return 'Connect with food markets\nand farms for organic streams.';
      default:
        return 'List, collect, recycle\nand earn.';
    }
  }

  List<Widget> _quickActionsForRole(BuildContext context, String? role) {
    final tiles = <({IconData icon, String label, VoidCallback onTap})>[
      if (role == 'RECYCLER' || role == 'COMPOST_BIOGAS_PRODUCER')
        (
          icon: Icons.add_box_outlined,
          label: 'Post Need',
          onTap: () => context.push('/publish-requirement'),
        )
      else
        (
          icon: Icons.delete_outline_rounded,
          label: 'List Waste',
          onTap: () => context.push('/list-waste'),
        ),
      if (role == 'COLLECTOR')
        (
          icon: Icons.local_shipping_outlined,
          label: 'Open Jobs',
          onTap: () => context.go('/activity'),
        )
      else
        (
          icon: Icons.local_shipping_outlined,
          label: 'Request\nCollection',
          onTap: () => context.push('/request-collection'),
        ),
      (
        icon: Icons.storefront_outlined,
        label: 'Marketplace',
        onTap: () => context.go('/market'),
      ),
      if (role == 'RECYCLER' || role == 'COMPOST_BIOGAS_PRODUCER')
        (
          icon: Icons.science_outlined,
          label: 'Recovery',
          onTap: () => context.push('/recovery'),
        )
      else
        (
          icon: Icons.menu_book_outlined,
          label: 'Education',
          onTap: () => context.push('/education'),
        ),
    ];

    return List.generate(tiles.length, (i) {
      final t = tiles[i];
      return Expanded(
        child: Padding(
          padding: EdgeInsets.only(right: i == tiles.length - 1 ? 0 : 10),
          child: GestureDetector(
            onTap: t.onTap,
            child: Container(
              height: 86,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              decoration: BoxDecoration(
                color: WasteWiseColors.forestCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: WasteWiseColors.forestBorder),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(t.icon, color: WasteWiseColors.leafBright, size: 24),
                  const SizedBox(height: 8),
                  Text(
                    t.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _MiniImpactTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  const _MiniImpactTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(
          color: WasteWiseColors.forestSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: WasteWiseColors.forestBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: WasteWiseColors.leafBright, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 11),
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

class _SmallStatChip extends StatelessWidget {
  final String label;
  final String value;

  const _SmallStatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: WasteWiseColors.forestCard.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WasteWiseColors.forestBorder),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: WasteWiseColors.leafBright,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
