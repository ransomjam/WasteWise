import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../authentication/presentation/auth_provider.dart';

final marketplaceProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, search) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/marketplace', queryParameters: {
    if (search.isNotEmpty) 'search': search,
  });
  return resp['data'] as Map<String, dynamic>;
});

/// Exact Screen 8 from reference screenshot: Marketplace (Available Waste | Material Needs)
class MarketplaceScreen extends ConsumerStatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  ConsumerState<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends ConsumerState<MarketplaceScreen> {
  final _searchCtrl = TextEditingController();
  int _tab = 0; // 0 = Available Waste, 1 = Material Needs
  String _searchQuery = '';
  String? _selectedCategorySlug;
  final Set<String> _bookmarkedIds = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fallbackAssetFor(Map<String, dynamic> item) {
    final slug = (item['category']?['slug'] as String?) ?? '';
    final title = (item['title'] as String? ?? '').toLowerCase();
    if (title.contains('cardboard') || title.contains('paper')) return 'assets/images/cardboard_paper.jpg';
    if (slug == 'organic' || title.contains('food')) return 'assets/images/organic_waste.jpg';
    return 'assets/images/pet_bottles.jpg';
  }

  @override
  Widget build(BuildContext context) {
    final marketAsync = ref.watch(marketplaceProvider(_searchQuery));
    final user = ref.watch(authProvider).user;

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: CustomAppBar(
        title: 'Marketplace',
        showBack: false,
        actions: [
          if (user?.isRecycler == true || user?.isCompostProducer == true || user?.isBuyer == true)
            IconButton(
              tooltip: 'Publish Material Need',
              onPressed: () => context.push('/publish-requirement'),
              icon: const Icon(Icons.add_circle_outline_rounded, color: WasteWiseColors.leafBright),
            ),
        ],
      ),
      body: WasteWiseBackground(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            children: [
              // Search bar + filter trigger (exact screenshot match)
              SearchField(
                controller: _searchCtrl,
                hintText: 'Search waste or materials...',
                onChanged: (v) => setState(() => _searchQuery = v.trim()),
                onFilterTap: () => _showCategoryFilterSheet(context),
              ),
              const SizedBox(height: 14),

              // Segmented pill toggle: Available Waste | Material Needs
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: WasteWiseColors.forestCard,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: WasteWiseColors.forestBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentPill(
                        label: 'Available Waste',
                        active: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                    ),
                    Expanded(
                      child: _SegmentPill(
                        label: 'Material Needs',
                        active: _tab == 1,
                        onTap: () => setState(() => _tab = 1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Expanded(
                child: marketAsync.when(
                  loading: () => const LoadingState(message: 'Loading marketplace...'),
                  error: (e, _) => ErrorState(
                    message: e.toString(),
                    onRetry: () => ref.invalidate(marketplaceProvider(_searchQuery)),
                  ),
                  data: (data) {
                    final availableWaste = ((data['availableWaste'] as List<dynamic>?) ?? [])
                        .cast<Map<String, dynamic>>()
                        .where((item) =>
                            _selectedCategorySlug == null ||
                            item['category']?['slug'] == _selectedCategorySlug)
                        .toList();
                    final materialNeeds = ((data['materialNeeds'] as List<dynamic>?) ?? [])
                        .cast<Map<String, dynamic>>()
                        .where((item) =>
                            _selectedCategorySlug == null ||
                            item['category']?['slug'] == _selectedCategorySlug)
                        .toList();

                    if (_tab == 0) {
                      if (availableWaste.isEmpty) {
                        return EmptyState(
                          icon: Icons.recycling_rounded,
                          title: 'No waste listings found',
                          subtitle: 'Be the first to list recyclable or organic materials in this category.',
                          actionLabel: 'List Waste',
                          onAction: () => context.push('/list-waste'),
                        );
                      }
                      return RefreshIndicator(
                        color: WasteWiseColors.leafBright,
                        onRefresh: () async => ref.invalidate(marketplaceProvider(_searchQuery)),
                        child: ListView.builder(
                          padding: const EdgeInsets.only(bottom: 100),
                          itemCount: availableWaste.length,
                          itemBuilder: (context, index) {
                            final item = availableWaste[index];
                            final id = item['id'] as String;
                            final images = (item['images'] as List<dynamic>?) ?? [];
                            final imgUrl = images.isNotEmpty ? images.first['url'] as String? : null;
                            final qty = (item['estimatedQuantity'] as num?)?.toStringAsFixed(0) ?? '0';
                            final unit = (item['unit'] as String? ?? 'KG').toLowerCase();
                            final isFree = item['isFreeForRecovery'] == true;
                            final price = item['askingPricePerUnit'];
                            final priceLabel = isFree || price == null || price == 0
                                ? 'For Compost / Biogas'
                                : '${item['currency'] ?? 'XAF'} $price/$unit';

                            return WasteListingCard(
                              title: item['title'] as String? ?? 'Waste Material',
                              quantityText: '$qty $unit',
                              location: item['city'] as String? ?? item['locationName'] as String? ?? '',
                              priceLabel: priceLabel,
                              imageUrl: imgUrl,
                              fallbackAsset: _fallbackAssetFor(item),
                              isBookmarked: _bookmarkedIds.contains(id),
                              onBookmark: () {
                                setState(() {
                                  if (_bookmarkedIds.contains(id)) {
                                    _bookmarkedIds.remove(id);
                                  } else {
                                    _bookmarkedIds.add(id);
                                  }
                                });
                              },
                              onTap: () => _showListingDetailSheet(context, item),
                            );
                          },
                        ),
                      );
                    }

                    // Material Needs Tab
                    if (materialNeeds.isEmpty) {
                      return EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'No material requirements yet',
                        subtitle: 'Recyclers, compost producers and buyers can publish what materials they need.',
                        actionLabel: 'Publish Need',
                        onAction: () => context.push('/publish-requirement'),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.only(bottom: 100),
                      itemCount: materialNeeds.length,
                      itemBuilder: (context, index) {
                        final need = materialNeeds[index];
                        final orgName = (need['organisation']?['name'] as String?) ??
                            (need['requester']?['fullName'] as String?) ??
                            'Verified Buyer';
                        final unit = (need['unit'] as String? ?? 'KG').toLowerCase();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: WasteWiseColors.forestCard,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: WasteWiseColors.forestBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      need['title'] as String? ?? '',
                                      style: const TextStyle(
                                        color: WasteWiseColors.naturalIvory,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: WasteWiseColors.leafBright.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      need['category']?['name'] as String? ?? 'Material',
                                      style: const TextStyle(
                                        color: WasteWiseColors.leafBright,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$orgName • ${need['preferredCity']}',
                                style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Need: ${need['requiredQuantity']} $unit (min ${need['minAcceptableQty']})',
                                    style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 13),
                                  ),
                                  if (need['offeredPricePerUnit'] != null)
                                    Text(
                                      '${need['currency'] ?? 'XAF'} ${need['offeredPricePerUnit']}/$unit',
                                      style: const TextStyle(
                                        color: WasteWiseColors.leafBright,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCategoryFilterSheet(BuildContext context) {
    final options = <(String?, String)>[
      (null, 'All Waste Divisions'),
      ('recyclable', 'Recyclable (Bin 1)'),
      ('organic', 'Organic & Agricultural (Bin 2)'),
      ('residual', 'Residual (Bin 3)'),
      ('specialised', 'Specialised & E-Waste'),
    ];
    showWasteWiseBottomSheet(
      context,
      title: 'Filter by Waste Division',
      child: Column(
        children: options.map((opt) {
          final active = _selectedCategorySlug == opt.$1;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(opt.$2, style: const TextStyle(color: WasteWiseColors.naturalIvory)),
            trailing: active ? const Icon(Icons.check_circle, color: WasteWiseColors.leafBright) : null,
            onTap: () {
              setState(() => _selectedCategorySlug = opt.$1);
              Navigator.of(context).pop();
            },
          );
        }).toList(),
      ),
    );
  }

  void _showListingDetailSheet(BuildContext context, Map<String, dynamic> item) {
    final user = ref.read(authProvider).user;
    final isOwn = user?.id == item['producerId'];
    final qtyCtrl = TextEditingController(text: '${item['estimatedQuantity']}');
    final priceCtrl = TextEditingController(text: '${item['askingPricePerUnit'] ?? 0}');
    final msgCtrl = TextEditingController();

    showWasteWiseBottomSheet(
      context,
      title: item['title'] as String? ?? 'Listing Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${item['estimatedQuantity']} ${(item['unit'] as String? ?? 'KG').toLowerCase()} • ${item['locationName'] ?? item['city']}',
            style: const TextStyle(color: WasteWiseColors.leafBright, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            item['description'] as String? ?? '',
            style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13.5, height: 1.4),
          ),
          const SizedBox(height: 16),
          if (isOwn) ...[
            PrimaryButton(
              label: 'Schedule Collection Pickup',
              showArrow: true,
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/request-collection', extra: item);
              },
            ),
            const SizedBox(height: 10),
            SecondaryButton(
              label: 'View Matching Receivers',
              leadingIcon: Icons.handshake_outlined,
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/matching');
              },
            ),
          ] else ...[
            AppTextField(
              controller: qtyCtrl,
              labelText: 'Requested Quantity (${item['unit']})',
              hintText: '100',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 10),
            AppTextField(
              controller: priceCtrl,
              labelText: 'Proposed Offer Price per Unit (XAF)',
              hintText: '150',
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 10),
            AppTextField(
              controller: msgCtrl,
              labelText: 'Message to Producer',
              hintText: 'Specify pickup readiness or quality notes...',
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Submit Material Offer',
              showArrow: true,
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).post('/matching/requests', data: {
                    'listingId': item['id'],
                    'requestedQuantity': double.tryParse(qtyCtrl.text) ?? 50,
                    'unit': item['unit'] ?? 'KG',
                    'proposedPricePerUnit': double.tryParse(priceCtrl.text) ?? 0,
                    'message': msgCtrl.text.trim(),
                  });
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Material offer submitted to producer!')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentPill({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          gradient: active ? WasteWiseColors.primaryCtaGradient : null,
          borderRadius: BorderRadius.circular(24),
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
