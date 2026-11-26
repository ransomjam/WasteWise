import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../authentication/presentation/auth_provider.dart';

final collectionDetailProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/collections/$id');
  return resp['data'] as Map<String, dynamic>;
});

/// Exact Screen 10 from reference screenshot: "Collection Tracking"
class CollectionTrackingScreen extends ConsumerStatefulWidget {
  final String collectionId;

  const CollectionTrackingScreen({super.key, required this.collectionId});

  @override
  ConsumerState<CollectionTrackingScreen> createState() => _CollectionTrackingScreenState();
}

class _CollectionTrackingScreenState extends ConsumerState<CollectionTrackingScreen> {
  bool _actionLoading = false;

  Future<void> _performAction(Future<void> Function() fn, String successMsg) async {
    setState(() => _actionLoading = true);
    try {
      await fn();
      ref.invalidate(collectionDetailProvider(widget.collectionId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMsg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  List<CollectionTimelineStep> _buildTimelineSteps(Map<String, dynamic> col) {
    final status = col['status'] as String? ?? 'REQUESTED';
    final createdAt = DateTime.tryParse(col['createdAt'] as String? ?? '');
    final createdStr = createdAt != null ? DateFormat('dd MMM, hh:mm a').format(createdAt) : 'Submitted';
    final collectorName = (col['collector']?['fullName'] as String?) ?? 'Awaiting collector';
    final eta = col['etaMinutes'];
    final actualQty = col['actualCollectedQty'];
    final deliveredQty = col['deliveredQuantity'];
    final unit = (col['unit'] as String? ?? 'KG').toLowerCase();

    const order = [
      'REQUESTED',
      'ASSIGNED',
      'ACCEPTED',
      'SCHEDULED',
      'IN_PROGRESS',
      'COLLECTED',
      'WEIGHED',
      'IN_TRANSIT',
      'DELIVERED',
      'CONFIRMED',
    ];
    final idx = order.indexOf(status);

    return [
      CollectionTimelineStep(
        title: 'Request Created',
        subtitle: createdStr,
        isCompleted: idx >= 0,
        isCurrent: idx == 0,
      ),
      CollectionTimelineStep(
        title: 'Collector Assigned',
        subtitle: collectorName,
        isCompleted: idx >= 1 && col['collectorId'] != null,
        isCurrent: idx == 1 || idx == 2 || idx == 3,
      ),
      CollectionTimelineStep(
        title: 'On the Way',
        subtitle: eta != null ? 'ETA: $eta min' : (idx >= 4 ? 'Collector en route' : 'Pending dispatch'),
        isCompleted: idx > 4,
        isCurrent: idx == 4,
        currentIcon: Icons.local_shipping_rounded,
      ),
      CollectionTimelineStep(
        title: 'Collection',
        subtitle: actualQty != null ? 'Weighed: $actualQty $unit' : 'Pending',
        isCompleted: idx >= 6,
        isCurrent: idx == 5 || idx == 6 || idx == 7,
        currentIcon: Icons.scale_rounded,
      ),
      CollectionTimelineStep(
        title: 'Delivery',
        subtitle: idx >= 9
            ? 'Confirmed ($deliveredQty $unit)'
            : (idx >= 8 ? 'Delivered — awaiting confirmation' : 'To receiver'),
        isCompleted: idx >= 9,
        isCurrent: idx == 8,
        currentIcon: Icons.verified_rounded,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(collectionDetailProvider(widget.collectionId));
    final user = ref.watch(authProvider).user;

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Collection Tracking'),
      body: WasteWiseBackground(
        child: SafeArea(
          top: false,
          child: detailAsync.when(
            loading: () => const LoadingState(message: 'Loading live collection status...'),
            error: (e, _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(collectionDetailProvider(widget.collectionId)),
            ),
            data: (col) {
              final code = col['collectionCode'] as String? ?? '';
              final status = col['status'] as String? ?? 'REQUESTED';
              final steps = _buildTimelineSteps(col);
              final isCollector = user?.isCollector == true || user?.isAdmin == true;
              final isProducerOrReceiver =
                  user?.id == col['producerId'] || user?.id == col['receiverId'] || user?.isAdmin == true;

              return Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        children: [
                          CollectionStatusTimeline(steps: steps),
                          const SizedBox(height: 12),

                          // Exact bottom Collection ID card with copy icon from screenshot
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                            decoration: BoxDecoration(
                              color: WasteWiseColors.forestCard,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: WasteWiseColors.forestBorder),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Collection ID',
                                        style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        code,
                                        style: const TextStyle(
                                          color: WasteWiseColors.naturalIvory,
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: code));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Copied $code to clipboard')),
                                    );
                                  },
                                  icon: const Icon(Icons.copy_rounded, color: WasteWiseColors.naturalIvory, size: 20),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Pickup & Weight Details Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: WasteWiseColors.forestCard.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: WasteWiseColors.forestBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (col['listing']?['title'] as String?) ?? 'Waste Material',
                                  style: const TextStyle(
                                    color: WasteWiseColors.naturalIvory,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Pickup: ${col['pickupLocationText']}',
                                  style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                                ),
                                Text(
                                  'Estimated: ${col['estimatedQuantity']} ${(col['unit'] as String? ?? 'KG').toLowerCase()}'
                                  '${col['actualCollectedQty'] != null ? ' • Weighed: ${col['actualCollectedQty']} ${(col['unit'] as String).toLowerCase()}' : ''}',
                                  style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Role-aware Operational Workflow Controls
                    const SizedBox(height: 12),
                    if (isCollector && status == 'REQUESTED')
                      PrimaryButton(
                        label: 'Accept Collection Job',
                        isLoading: _actionLoading,
                        onPressed: () => _performAction(
                          () => ref.read(apiClientProvider).post('/collections/${widget.collectionId}/assign', data: {'action': 'ACCEPT'}),
                          'Collection job accepted!',
                        ),
                      ),
                    if (isCollector && (status == 'ACCEPTED' || status == 'ASSIGNED' || status == 'SCHEDULED'))
                      PrimaryButton(
                        label: 'Start Pickup (On the Way)',
                        isLoading: _actionLoading,
                        onPressed: () => _performAction(
                          () => ref.read(apiClientProvider).patch(
                                '/collections/${widget.collectionId}/status',
                                data: {'status': 'IN_PROGRESS', 'etaMinutes': 20, 'note': 'En route to pickup'},
                              ),
                          'Status updated: On the Way',
                        ),
                      ),
                    if (isCollector && (status == 'IN_PROGRESS' || status == 'COLLECTED'))
                      PrimaryButton(
                        label: 'Record Waste Weight',
                        isLoading: _actionLoading,
                        onPressed: () => _showWeighingSheet(context, col),
                      ),
                    if (isCollector && (status == 'WEIGHED' || status == 'IN_TRANSIT'))
                      PrimaryButton(
                        label: 'Submit Delivery & Evidence',
                        isLoading: _actionLoading,
                        onPressed: () => _showDeliverySheet(context, col),
                      ),
                    if (isProducerOrReceiver && status == 'DELIVERED')
                      PrimaryButton(
                        label: 'Confirm Material Delivery',
                        isLoading: _actionLoading,
                        onPressed: () => _performAction(
                          () => ref.read(apiClientProvider).post(
                                '/collections/${widget.collectionId}/confirm-delivery',
                                data: {'notes': 'Confirmed via WasteWise mobile app'},
                              ),
                          'Delivery confirmed!',
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _showWeighingSheet(BuildContext context, Map<String, dynamic> col) {
    final weightCtrl = TextEditingController(text: '${col['estimatedQuantity']}');
    final notesCtrl = TextEditingController();
    showWasteWiseBottomSheet(
      context,
      title: 'Record Collected Weight',
      child: Column(
        children: [
          AppTextField(
            controller: weightCtrl,
            labelText: 'Actual Weight (${col['unit']})',
            hintText: '245',
            keyboardType: TextInputType.number,
            prefixIcon: Icons.scale_outlined,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: notesCtrl,
            labelText: 'Weighing / Discrepancy Notes',
            hintText: 'Optional weighing scale notes',
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Save Weighing Record',
            onPressed: () {
              Navigator.of(context).pop();
              _performAction(
                () => ref.read(apiClientProvider).post('/collections/${widget.collectionId}/weighing', data: {
                  'stage': 'PICKUP',
                  'actualWeight': double.tryParse(weightCtrl.text) ?? 100,
                  'unit': col['unit'] ?? 'KG',
                  'discrepancyNotes': notesCtrl.text.trim(),
                }),
                'Weighing record saved',
              );
            },
          ),
        ],
      ),
    );
  }

  void _showDeliverySheet(BuildContext context, Map<String, dynamic> col) {
    final qtyCtrl = TextEditingController(text: '${col['actualCollectedQty'] ?? col['estimatedQuantity']}');
    final destCtrl = TextEditingController(
      text: (col['deliveryLocationText'] as String?) ?? 'GreenLoop Recycling Facility',
    );
    showWasteWiseBottomSheet(
      context,
      title: 'Submit Delivery Record',
      child: Column(
        children: [
          AppTextField(
            controller: qtyCtrl,
            labelText: 'Delivered Quantity (${col['unit']})',
            hintText: '245',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: destCtrl,
            labelText: 'Receiving Facility / Destination',
            hintText: 'GreenLoop Recycling Facility',
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Complete Delivery',
            onPressed: () {
              Navigator.of(context).pop();
              _performAction(
                () => ref.read(apiClientProvider).post('/collections/${widget.collectionId}/delivery', data: {
                  'deliveredQuantity': double.tryParse(qtyCtrl.text) ?? 100,
                  'unit': col['unit'] ?? 'KG',
                  'destinationName': destCtrl.text.trim(),
                }),
                'Delivery recorded!',
              );
            },
          ),
        ],
      ),
    );
  }
}
