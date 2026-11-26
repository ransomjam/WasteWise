import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../dashboard/presentation/dashboard_screen.dart';

final myListingsForCollectionProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/waste/listings', queryParameters: {'mine': 'true'});
  final mine = (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
  if (mine.isNotEmpty) return mine;
  // Also allow selecting from available listings if user is a receiver scheduling pickup
  final allResp = await api.get('/waste/listings');
  return (allResp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

/// Exact Screen 9 from reference screenshot: "Request Collection"
class RequestCollectionScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? initialListing;

  const RequestCollectionScreen({super.key, this.initialListing});

  @override
  ConsumerState<RequestCollectionScreen> createState() => _RequestCollectionScreenState();
}

class _RequestCollectionScreenState extends ConsumerState<RequestCollectionScreen> {
  Map<String, dynamic>? _selectedListing;
  String _pickupLocation = 'Bambili, Tubah';
  DateTime _preferredDate = DateTime.now().add(const Duration(days: 2));
  String _preferredTime = '9:00 AM – 12:00 PM';
  bool _submitting = false;

  static const _timeWindows = [
    '7:00 AM – 9:00 AM',
    '9:00 AM – 12:00 PM',
    '12:00 PM – 3:00 PM',
    '3:00 PM – 6:00 PM',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialListing != null) {
      _selectedListing = widget.initialListing;
      _pickupLocation =
          (widget.initialListing!['locationName'] as String?) ?? 'Bambili, Tubah';
    }
  }

  Future<void> _pickLocation() async {
    final ctrl = TextEditingController(text: _pickupLocation);
    await showWasteWiseBottomSheet(
      context,
      title: 'Pickup Location',
      child: Column(
        children: [
          AppTextField(
            controller: ctrl,
            hintText: 'Enter street, quarter, and city',
            prefixIcon: Icons.location_on_outlined,
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Save Location',
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                setState(() => _pickupLocation = ctrl.text.trim());
              }
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _preferredDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: WasteWiseColors.leafBright,
            onPrimary: WasteWiseColors.midnightForest,
            surface: WasteWiseColors.forestSurface,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _preferredDate = picked);
  }

  Future<void> _pickTimeWindow() async {
    await showWasteWiseBottomSheet(
      context,
      title: 'Preferred Time Window',
      child: Column(
        children: _timeWindows.map((tw) {
          final active = _preferredTime == tw;
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tw, style: const TextStyle(color: WasteWiseColors.naturalIvory)),
            trailing: active ? const Icon(Icons.check_circle, color: WasteWiseColors.leafBright) : null,
            onTap: () {
              setState(() => _preferredTime = tw);
              Navigator.of(context).pop();
            },
          );
        }).toList(),
      ),
    );
  }

  Future<void> _submitCollection() async {
    if (_selectedListing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please create or select a waste listing first')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final api = ref.read(apiClientProvider);
      final resp = await api.post('/collections', data: {
        'listingId': _selectedListing!['id'],
        'pickupLocationText': _pickupLocation,
        'scheduledDate': _preferredDate.toIso8601String(),
        'preferredTimeWindow': _preferredTime,
        'estimatedQuantity': (_selectedListing!['estimatedQuantity'] as num?)?.toDouble() ?? 50,
        'unit': _selectedListing!['unit'] ?? 'KG',
      });
      final colId = resp['data']['id'] as String;
      ref.invalidate(dashboardDataProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Collection request created!')),
        );
        context.pushReplacement('/collections/$colId');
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
    final listingsAsync = ref.watch(myListingsForCollectionProvider);
    final dateFmt = DateFormat('EEE, dd MMM yyyy');

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Request Collection'),
      body: WasteWiseBackground(
        child: SafeArea(
          top: false,
          child: listingsAsync.when(
            loading: () => const LoadingState(message: 'Preparing collection scheduler...'),
            error: (e, _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(myListingsForCollectionProvider),
            ),
            data: (listings) {
              if (_selectedListing == null && listings.isNotEmpty) {
                _selectedListing = listings.first;
                _pickupLocation =
                    (_selectedListing!['locationName'] as String?) ?? _pickupLocation;
              }

              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        children: [
                          // Hero waste collection truck image (exact match to screenshot)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: AspectRatio(
                              aspectRatio: 16 / 9.2,
                              child: Image.asset(
                                'assets/images/collection_truck.jpg',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'Schedule a Collection',
                            style: TextStyle(
                              color: WasteWiseColors.naturalIvory,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (listings.isNotEmpty) ...[
                            DropdownButtonFormField<String>(
                              initialValue: _selectedListing?['id'] as String?,
                              dropdownColor: WasteWiseColors.forestSurface,
                              style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 14),
                              decoration: const InputDecoration(
                                labelText: 'Waste Listing to Collect',
                                prefixIcon: Icon(Icons.recycling_rounded, color: WasteWiseColors.leafBright),
                              ),
                              items: listings
                                  .map(
                                    (l) => DropdownMenuItem(
                                      value: l['id'] as String,
                                      child: Text(
                                        '${l['title']} (${l['estimatedQuantity']} ${(l['unit'] as String).toLowerCase()})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (id) {
                                final match = listings.firstWhere((l) => l['id'] == id);
                                setState(() {
                                  _selectedListing = match;
                                  _pickupLocation = (match['locationName'] as String?) ?? _pickupLocation;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Exact 3 selector rows from screenshot: Pickup Location, Preferred Date, Preferred Time
                          _ScheduleRowCard(
                            icon: Icons.location_on_outlined,
                            label: 'Pickup Location',
                            value: _pickupLocation,
                            onTap: _pickLocation,
                          ),
                          const SizedBox(height: 12),
                          _ScheduleRowCard(
                            icon: Icons.calendar_today_outlined,
                            label: 'Preferred Date',
                            value: dateFmt.format(_preferredDate),
                            onTap: _pickDate,
                          ),
                          const SizedBox(height: 12),
                          _ScheduleRowCard(
                            icon: Icons.access_time_rounded,
                            label: 'Preferred Time',
                            value: _preferredTime,
                            onTap: _pickTimeWindow,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: 'Request Collection',
                      showArrow: true,
                      isLoading: _submitting,
                      onPressed: _submitCollection,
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
}

class _ScheduleRowCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _ScheduleRowCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: WasteWiseColors.forestCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: WasteWiseColors.forestBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: WasteWiseColors.sageGreen, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontSize: 15,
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
  }
}
