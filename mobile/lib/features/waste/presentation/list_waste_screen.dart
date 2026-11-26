import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../dashboard/presentation/dashboard_screen.dart';

final wasteCategoriesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/waste/categories');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

/// Exact Screen 7 from reference screenshot: 3-step "List Waste" wizard
/// Step 1: Category (2x2 grid) -> Step 2: Details -> Step 3: Photos & Publish
class ListWasteScreen extends ConsumerStatefulWidget {
  const ListWasteScreen({super.key});

  @override
  ConsumerState<ListWasteScreen> createState() => _ListWasteScreenState();
}

class _ListWasteScreenState extends ConsumerState<ListWasteScreen> {
  int _step = 0; // 0 = Category, 1 = Details, 2 = Photos & Preview
  Map<String, dynamic>? _selectedCategory;
  Map<String, dynamic>? _selectedType;

  final _detailsFormKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '100');
  final _priceCtrl = TextEditingController(text: '100');
  final _locationCtrl = TextEditingController(text: 'Bambili, Tubah');
  final _cityCtrl = TextEditingController(text: 'Bambili');
  final _descCtrl = TextEditingController();
  String _unit = 'KG';
  final String _qualityGrade = 'Clean / Sorted';
  bool _isFreeForRecovery = false;
  List<XFile> _images = [];
  bool _submitting = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _locationCtrl.dispose();
    _cityCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  IconData _iconForCategory(String slug) {
    switch (slug) {
      case 'recyclable':
        return Icons.recycling_rounded;
      case 'organic':
        return Icons.eco_rounded;
      case 'residual':
        return Icons.delete_outline_rounded;
      case 'specialised':
        return Icons.biotech_rounded;
      default:
        return Icons.category_outlined;
    }
  }

  Future<void> _publishListing() async {
    if (_selectedCategory == null || _selectedType == null) return;
    setState(() => _submitting = true);
    try {
      final api = ref.read(apiClientProvider);
      final resp = await api.post('/waste/listings', data: {
        'categoryId': _selectedCategory!['id'],
        'wasteTypeId': _selectedType!['id'],
        'title': _titleCtrl.text.trim().isEmpty
            ? _selectedType!['name']
            : _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim().isEmpty
            ? 'Source-separated ${_selectedType!['name']} ready for recovery.'
            : _descCtrl.text.trim(),
        'estimatedQuantity': double.tryParse(_qtyCtrl.text.trim()) ?? 50,
        'unit': _unit,
        'qualityGrade': _qualityGrade,
        'askingPricePerUnit': _isFreeForRecovery ? 0 : (double.tryParse(_priceCtrl.text.trim()) ?? 0),
        'isFreeForRecovery': _isFreeForRecovery,
        'locationName': _locationCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'status': 'AVAILABLE',
      });

      final listingId = resp['data']['id'] as String;

      // Upload attached images to backend cloud storage endpoint
      if (_images.isNotEmpty) {
        final formData = FormData();
        for (final xfile in _images) {
          final bytes = await xfile.readAsBytes();
          formData.files.add(
            MapEntry(
              'images',
              MultipartFile.fromBytes(bytes, filename: xfile.name),
            ),
          );
        }
        await api.dio.post('/waste/listings/$listingId/images', data: formData);
      }

      ref.invalidate(dashboardDataProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Waste listing published and matched with receivers!')),
        );
        context.go('/market');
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
      appBar: CustomAppBar(
        title: 'List Waste',
        onBack: () {
          if (_step > 0) {
            setState(() => _step -= 1);
          } else {
            context.pop();
          }
        },
      ),
      body: WasteWiseBackground(
        child: SafeArea(
          top: false,
          child: catsAsync.when(
            loading: () => const LoadingState(message: 'Loading waste categories...'),
            error: (e, _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(wasteCategoriesProvider),
            ),
            data: (categories) {
              if (_selectedCategory == null && categories.isNotEmpty) {
                _selectedCategory = categories.first;
                final types = (_selectedCategory!['wasteTypes'] as List<dynamic>?) ?? [];
                if (types.isNotEmpty) {
                  _selectedType = types.first as Map<String, dynamic>;
                  _titleCtrl.text = _selectedType!['name'] as String;
                  final p = _selectedType!['indicativePricePerUnit'];
                  if (p != null) _priceCtrl.text = '$p';
                }
              }

              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  children: [
                    // Exact 3-step indicator matching screenshot: (1) Category — (2) Details — (3) Photos
                    _WizardStepper(currentStep: _step),
                    const SizedBox(height: 24),
                    Expanded(
                      child: _step == 0
                          ? _buildStepCategory(categories)
                          : _step == 1
                              ? _buildStepDetails()
                              : _buildStepPhotosAndPreview(),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: _step == 2 ? 'Publish Listing' : 'Next',
                      showArrow: true,
                      isLoading: _submitting,
                      onPressed: () {
                        if (_step == 0) {
                          if (_selectedCategory == null) return;
                          setState(() => _step = 1);
                        } else if (_step == 1) {
                          if (_detailsFormKey.currentState?.validate() ?? false) {
                            setState(() => _step = 2);
                          }
                        } else {
                          _publishListing();
                        }
                      },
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

  Widget _buildStepCategory(List<Map<String, dynamic>> categories) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Waste Category',
          style: TextStyle(
            color: WasteWiseColors.naturalIvory,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: GridView.builder(
            itemCount: categories.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.98,
            ),
            itemBuilder: (context, index) {
              final cat = categories[index];
              final isSelected = _selectedCategory?['id'] == cat['id'];
              return WasteCategoryCard(
                title: cat['name'] as String,
                subtitle: cat['subtitle'] as String? ?? '',
                icon: _iconForCategory(cat['slug'] as String? ?? ''),
                selected: isSelected,
                onTap: () {
                  final types = (cat['wasteTypes'] as List<dynamic>?) ?? [];
                  final firstType = types.isNotEmpty ? types.first as Map<String, dynamic> : null;
                  setState(() {
                    _selectedCategory = cat;
                    _selectedType = firstType;
                    if (firstType != null) {
                      _titleCtrl.text = firstType['name'] as String;
                      final price = firstType['indicativePricePerUnit'];
                      _priceCtrl.text = price != null ? '$price' : '0';
                    }
                    _isFreeForRecovery = cat['slug'] == 'organic' || cat['slug'] == 'residual';
                  });
                },
              );
            },
          ),
        ),
        if (_selectedCategory?['slug'] == 'residual')
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: WasteWiseColors.forestCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: WasteWiseColors.warningAmber.withValues(alpha: 0.5)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: WasteWiseColors.warningAmber, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bin 3 Residual waste is routed strictly to authorised disposal facilities. Never burn waste.',
                    style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStepDetails() {
    final types = (_selectedCategory?['wasteTypes'] as List<dynamic>?)
            ?.cast<Map<String, dynamic>>() ??
        [];
    return Form(
      key: _detailsFormKey,
      child: ListView(
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedType?['id'] as String?,
            dropdownColor: WasteWiseColors.forestSurface,
            style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 14.5),
            decoration: const InputDecoration(
              labelText: 'Material / Waste Type',
              prefixIcon: Icon(Icons.category_outlined, color: WasteWiseColors.sageGreen),
            ),
            items: types
                .map((t) => DropdownMenuItem(value: t['id'] as String, child: Text(t['name'] as String)))
                .toList(),
            onChanged: (val) {
              final found = types.firstWhere((t) => t['id'] == val);
              setState(() {
                _selectedType = found;
                _titleCtrl.text = found['name'] as String;
              });
            },
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _titleCtrl,
            labelText: 'Listing Title',
            hintText: 'e.g., Clean PET Plastic Bottles',
            prefixIcon: Icons.title_rounded,
            validator: (v) => (v == null || v.trim().length < 3) ? 'Enter a title' : null,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: AppTextField(
                  controller: _qtyCtrl,
                  labelText: 'Estimated Quantity',
                  hintText: '300',
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.scale_outlined,
                  validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Valid qty required' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: _unit,
                  dropdownColor: WasteWiseColors.forestSurface,
                  style: const TextStyle(color: WasteWiseColors.naturalIvory),
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: const ['KG', 'TONNES', 'BAGS', 'BALES', 'LITRES', 'UNITS']
                      .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                      .toList(),
                  onChanged: (v) => setState(() => _unit = v ?? 'KG'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: WasteWiseColors.leafBright,
            title: const Text('Free for Verified Recovery / Compost',
                style: TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 14)),
            value: _isFreeForRecovery,
            onChanged: (v) => setState(() => _isFreeForRecovery = v),
          ),
          if (!_isFreeForRecovery) ...[
            AppTextField(
              controller: _priceCtrl,
              labelText: 'Asking Price per $_unit (XAF)',
              hintText: '150',
              keyboardType: TextInputType.number,
              prefixIcon: Icons.payments_outlined,
            ),
            const SizedBox(height: 14),
          ],
          AppTextField(
            controller: _locationCtrl,
            labelText: 'Pickup Address / Landmark',
            hintText: 'Bambili, Tubah',
            prefixIcon: Icons.location_on_outlined,
            validator: (v) => (v == null || v.trim().length < 2) ? 'Location is required' : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _cityCtrl,
            labelText: 'City',
            hintText: 'Bambili',
            prefixIcon: Icons.location_city_rounded,
            validator: (v) => (v == null || v.trim().length < 2) ? 'City is required' : null,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _descCtrl,
            labelText: 'Condition & Sorting Notes',
            hintText: 'Describe cleanliness, sorting bin, and pickup access...',
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildStepPhotosAndPreview() {
    return ListView(
      children: [
        ImageUploadComponent(
          selectedImages: _images,
          onImagesChanged: (imgs) => setState(() => _images = imgs),
        ),
        const SizedBox(height: 20),
        const Text(
          'Listing Preview',
          style: TextStyle(
            color: WasteWiseColors.naturalIvory,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: WasteWiseColors.forestCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: WasteWiseColors.forestBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _titleCtrl.text.isEmpty ? (_selectedType?['name'] ?? '') : _titleCtrl.text,
                style: const TextStyle(
                  color: WasteWiseColors.naturalIvory,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_selectedCategory?['name']} • ${_qtyCtrl.text} $_unit • ${_cityCtrl.text}',
                style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Text(
                _isFreeForRecovery
                    ? 'For Compost / Recovery (Free)'
                    : 'XAF ${_priceCtrl.text}/${_unit.toLowerCase()}',
                style: const TextStyle(
                  color: WasteWiseColors.leafBright,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WizardStepper extends StatelessWidget {
  final int currentStep;
  const _WizardStepper({required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final labels = ['Category', 'Details', 'Photos'];
    return Row(
      children: List.generate(3, (i) {
        final active = i <= currentStep;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: active ? WasteWiseColors.primaryCtaGradient : null,
                        color: active ? null : WasteWiseColors.forestCard,
                        border: Border.all(
                          color: active ? WasteWiseColors.leafBright : WasteWiseColors.forestBorder,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: active ? WasteWiseColors.midnightForest : WasteWiseColors.sageGreen,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      labels[i],
                      style: TextStyle(
                        color: active ? WasteWiseColors.naturalIvory : WasteWiseColors.textMuted,
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (i < 2)
                Expanded(
                  child: Container(
                    height: 1.5,
                    margin: const EdgeInsets.only(bottom: 18),
                    color: i < currentStep ? WasteWiseColors.leafBright : WasteWiseColors.forestBorder,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}
