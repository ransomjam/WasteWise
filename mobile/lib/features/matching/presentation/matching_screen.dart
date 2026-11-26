import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../waste/presentation/list_waste_screen.dart';

final matchingOpportunitiesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/matching/opportunities');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

class MatchingScreen extends ConsumerWidget {
  const MatchingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchAsync = ref.watch(matchingOpportunitiesProvider);

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Matching Opportunities'),
      body: WasteWiseBackground(
        child: matchAsync.when(
          loading: () => const LoadingState(message: 'Finding verified waste matches...'),
          error: (e, _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(matchingOpportunitiesProvider),
          ),
          data: (ops) {
            if (ops.isEmpty) {
              return EmptyState(
                icon: Icons.handshake_outlined,
                title: 'No supply-demand matches yet',
                subtitle: 'Publish a waste listing or material requirement so the WasteWise matching engine can pair you.',
                actionLabel: 'Open Marketplace',
                onAction: () => context.go('/market'),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: ops.length,
              itemBuilder: (context, index) {
                final op = ops[index];
                final score = (op['score'] as num?)?.round() ?? 0;
                final listing = (op['listing'] as Map<String, dynamic>?) ?? {};
                final req = (op['requirement'] as Map<String, dynamic>?) ?? {};
                final reasons = ((op['explanations'] as List<dynamic>?) ?? []).cast<String>();
                final orgName = (req['organisation']?['name'] as String?) ?? 'Verified Partner';

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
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
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: WasteWiseColors.primaryCtaGradient,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$score% Match',
                              style: const TextStyle(
                                color: WasteWiseColors.midnightForest,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              orgName,
                              style: const TextStyle(
                                color: WasteWiseColors.naturalIvory,
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${listing['title']} (${listing['estimatedQuantity']} ${(listing['unit'] as String? ?? 'KG').toLowerCase()}) ↔ ${req['title']}',
                        style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                      ),
                      const SizedBox(height: 10),
                      ...reasons.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.check_circle_outline, size: 15, color: WasteWiseColors.leafBright),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(r, style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 12.5)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        height: 44,
                        label: 'Schedule Collection with Match',
                        onPressed: () => context.push('/request-collection', extra: listing),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class PublishRequirementScreen extends ConsumerStatefulWidget {
  const PublishRequirementScreen({super.key});

  @override
  ConsumerState<PublishRequirementScreen> createState() => _PublishRequirementScreenState();
}

class _PublishRequirementScreenState extends ConsumerState<PublishRequirementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1000');
  final _minQtyCtrl = TextEditingController(text: '100');
  final _priceCtrl = TextEditingController(text: '150');
  final _cityCtrl = TextEditingController(text: 'Bambili');
  String? _categoryId;
  bool _submitting = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    _minQtyCtrl.dispose();
    _priceCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _categoryId == null) return;
    setState(() => _submitting = true);
    try {
      await ref.read(apiClientProvider).post('/material-requirements', data: {
        'categoryId': _categoryId,
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'requiredQuantity': double.tryParse(_qtyCtrl.text) ?? 500,
        'minAcceptableQty': double.tryParse(_minQtyCtrl.text) ?? 50,
        'offeredPricePerUnit': double.tryParse(_priceCtrl.text) ?? 0,
        'preferredCity': _cityCtrl.text.trim(),
        'unit': 'KG',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Material requirement published and matched!')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catsAsync = ref.watch(wasteCategoriesProvider);
    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Publish Material Need'),
      body: WasteWiseBackground(
        child: catsAsync.when(
          loading: () => const LoadingState(),
          error: (e, _) => ErrorState(message: e.toString(), onRetry: () => ref.invalidate(wasteCategoriesProvider)),
          data: (cats) {
            _categoryId ??= cats.isNotEmpty ? cats.first['id'] as String : null;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _categoryId,
                      dropdownColor: WasteWiseColors.forestSurface,
                      style: const TextStyle(color: WasteWiseColors.naturalIvory),
                      decoration: const InputDecoration(labelText: 'Material Category'),
                      items: cats
                          .map((c) => DropdownMenuItem(value: c['id'] as String, child: Text(c['name'] as String)))
                          .toList(),
                      onChanged: (v) => setState(() => _categoryId = v),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _titleCtrl,
                      labelText: 'Requirement Title',
                      hintText: 'e.g., Weekly Sorted PET Plastic Supply',
                      validator: (v) => (v == null || v.length < 3) ? 'Title required' : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _qtyCtrl,
                            labelText: 'Target Qty (kg)',
                            hintText: '1000',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            controller: _minQtyCtrl,
                            labelText: 'Min Qty (kg)',
                            hintText: '100',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _priceCtrl,
                      labelText: 'Offered Price per kg (XAF)',
                      hintText: '150',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _cityCtrl,
                      labelText: 'Preferred City',
                      hintText: 'Bambili',
                      validator: (v) => (v == null || v.isEmpty) ? 'City required' : null,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _descCtrl,
                      labelText: 'Specifications & Quality Notes',
                      hintText: 'Clean, sorted, zero moisture contamination...',
                      maxLines: 3,
                      validator: (v) => (v == null || v.length < 5) ? 'Provide brief description' : null,
                    ),
                    const SizedBox(height: 22),
                    PrimaryButton(
                      label: 'Publish Requirement',
                      showArrow: true,
                      isLoading: _submitting,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
