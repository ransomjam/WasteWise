import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../authentication/presentation/auth_provider.dart';

final collectionsListProvider =
    FutureProvider.autoDispose.family<List<Map<String, dynamic>>, bool>((ref, availableOnly) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/collections', queryParameters: {
    if (availableOnly) 'available': 'true',
  });
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

final materialOffersProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/matching/requests');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  int _tab = 0; // 0 = My Collections, 1 = Open Collector Jobs / Offers

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isCollector = user?.isCollector == true;
    final myColsAsync = ref.watch(collectionsListProvider(false));
    final openJobsAsync = isCollector ? ref.watch(collectionsListProvider(true)) : null;
    final offersAsync = !isCollector ? ref.watch(materialOffersProvider) : null;

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: CustomAppBar(
        title: 'Activity',
        showBack: false,
        actions: [
          IconButton(
            tooltip: 'Transactions',
            onPressed: () => context.push('/transactions'),
            icon: const Icon(Icons.receipt_long_rounded, color: WasteWiseColors.leafBright),
          ),
          IconButton(
            tooltip: 'Resource Recovery',
            onPressed: () => context.push('/recovery'),
            icon: const Icon(Icons.eco_outlined, color: WasteWiseColors.sageGreen),
          ),
        ],
      ),
      body: WasteWiseBackground(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _TabChip(
                      label: isCollector ? 'Assigned Jobs' : 'Collections',
                      active: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TabChip(
                      label: isCollector ? 'Available Jobs' : 'Offers & Orders',
                      active: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _tab == 0
                    ? _buildCollectionsList(myColsAsync, false)
                    : isCollector
                        ? _buildCollectionsList(openJobsAsync!, true)
                        : _buildOffersList(offersAsync!),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollectionsList(AsyncValue<List<Map<String, dynamic>>> asyncVal, bool availableOnly) {
    return asyncVal.when(
      loading: () => const LoadingState(message: 'Loading collections...'),
      error: (e, _) => ErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(collectionsListProvider(availableOnly)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return EmptyState(
            icon: Icons.local_shipping_outlined,
            title: availableOnly ? 'No open pickup jobs right now' : 'No collections scheduled',
            subtitle: availableOnly
                ? 'Pull to refresh when producers publish new pickup requests.'
                : 'Schedule a waste collection to track pickup, weighing, and delivery.',
            actionLabel: availableOnly ? null : 'Request Collection',
            onAction: availableOnly ? null : () => context.push('/request-collection'),
          );
        }
        return RefreshIndicator(
          color: WasteWiseColors.leafBright,
          onRefresh: () async => ref.invalidate(collectionsListProvider(availableOnly)),
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 100),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final c = items[index];
              final status = (c['status'] as String? ?? 'REQUESTED').replaceAll('_', ' ');
              return GestureDetector(
                onTap: () => context.push('/collections/${c['id']}'),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: WasteWiseColors.forestCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: WasteWiseColors.forestBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: WasteWiseColors.leafBright.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.local_shipping_rounded, color: WasteWiseColors.leafBright),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (c['listing']?['title'] as String?) ?? 'Waste Collection',
                              style: const TextStyle(
                                color: WasteWiseColors.naturalIvory,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${c['collectionCode']} • ${c['pickupLocationText']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '$status • ${c['estimatedQuantity']} ${(c['unit'] as String? ?? 'KG').toLowerCase()}',
                              style: const TextStyle(
                                color: WasteWiseColors.leafBright,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: WasteWiseColors.sageGreen),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildOffersList(AsyncValue<List<Map<String, dynamic>>> asyncVal) {
    final user = ref.watch(authProvider).user;
    return asyncVal.when(
      loading: () => const LoadingState(message: 'Loading material offers...'),
      error: (e, _) => ErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(materialOffersProvider),
      ),
      data: (offers) {
        if (offers.isEmpty) {
          return EmptyState(
            icon: Icons.handshake_outlined,
            title: 'No material offers yet',
            subtitle: 'Browse the marketplace to negotiate or accept material offers.',
            actionLabel: 'Open Marketplace',
            onAction: () => context.go('/market'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 100),
          itemCount: offers.length,
          itemBuilder: (context, index) {
            final offer = offers[index];
            final isProducer = offer['producerId'] == user?.id;
            final status = offer['status'] as String? ?? 'PENDING';
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: WasteWiseColors.forestCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: WasteWiseColors.forestBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          (offer['listing']?['title'] as String?) ?? 'Material Offer',
                          style: const TextStyle(
                            color: WasteWiseColors.naturalIvory,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Text(
                        status,
                        style: const TextStyle(
                          color: WasteWiseColors.leafBright,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Qty: ${offer['requestedQuantity']} ${(offer['unit'] as String? ?? 'KG').toLowerCase()}'
                    '${offer['proposedPricePerUnit'] != null ? ' • XAF ${offer['proposedPricePerUnit']}/unit' : ''}',
                    style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                  ),
                  if (isProducer && status == 'PENDING') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            height: 40,
                            label: 'Accept',
                            onPressed: () => _respondOffer(offer['id'] as String, 'ACCEPTED'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            height: 40,
                            label: 'Decline',
                            onPressed: () => _respondOffer(offer['id'] as String, 'REJECTED'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _respondOffer(String id, String status) async {
    try {
      await ref.read(apiClientProvider).patch('/matching/requests/$id/respond', data: {'status': status});
      ref.invalidate(materialOffersProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Offer $status')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TabChip({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          gradient: active ? WasteWiseColors.primaryCtaGradient : null,
          color: active ? null : WasteWiseColors.forestCard,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: active ? WasteWiseColors.leafBright : WasteWiseColors.forestBorder,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? WasteWiseColors.midnightForest : WasteWiseColors.sageGreen,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
