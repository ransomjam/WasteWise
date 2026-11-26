import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_logo.dart';

final educationArticlesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/education/articles');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

final campaignsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/campaigns');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

/// Exact Screen 11 from reference screenshot: "Education" + Community Campaigns
class EducationScreen extends ConsumerStatefulWidget {
  const EducationScreen({super.key});

  @override
  ConsumerState<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends ConsumerState<EducationScreen> {
  String _selectedChip = 'All';

  static const _chips = ['All', 'Sorting', 'Recycling', 'Compost', 'Campaigns'];

  String? _chipToCategory(String chip) {
    switch (chip) {
      case 'Sorting':
        return 'SORTING';
      case 'Recycling':
        return 'RECYCLING';
      case 'Compost':
        return 'COMPOST';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final articlesAsync = ref.watch(educationArticlesProvider);
    final campaignsAsync = ref.watch(campaignsProvider);

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: CustomAppBar(
        title: 'Education',
        actions: [
          IconButton(
            tooltip: 'Report Environmental Issue',
            onPressed: () => _showEnvironmentalReportSheet(context),
            icon: const Icon(Icons.flag_outlined, color: WasteWiseColors.leafBright),
          ),
        ],
      ),
      body: WasteWiseBackground(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            children: [
              // Horizontal filter pills matching screenshot: All | Sorting | Recycling | Compost | Campaigns
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _chips.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final chip = _chips[index];
                    final active = _selectedChip == chip;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedChip = chip),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: active ? WasteWiseColors.primaryCtaGradient : null,
                          color: active ? null : WasteWiseColors.forestCard,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: active ? WasteWiseColors.leafBright : WasteWiseColors.forestBorder,
                          ),
                        ),
                        child: Text(
                          chip,
                          style: TextStyle(
                            color: active ? WasteWiseColors.midnightForest : WasteWiseColors.sageGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),

              Expanded(
                child: _selectedChip == 'Campaigns'
                    ? _buildCampaignsList(campaignsAsync)
                    : _buildArticlesView(articlesAsync),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArticlesView(AsyncValue<List<Map<String, dynamic>>> articlesAsync) {
    return articlesAsync.when(
      loading: () => const LoadingState(message: 'Loading educational guides...'),
      error: (e, _) => ErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(educationArticlesProvider),
      ),
      data: (articles) {
        final filterCat = _chipToCategory(_selectedChip);
        final filtered = filterCat == null
            ? articles
            : articles.where((a) => a['category'] == filterCat).toList();

        if (filtered.isEmpty) {
          return const EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'No articles in this category',
            subtitle: 'Check back soon for new circular economy guides.',
          );
        }

        final featured = filtered.firstWhere(
          (a) => a['isFeatured'] == true,
          orElse: () => filtered.first,
        );
        final rest = filtered.where((a) => a['id'] != featured['id']).toList();

        return ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // Featured 3-Bin Hero Card (exact match to screenshot!)
            GestureDetector(
              onTap: () => _openArticleDetail(context, featured),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: WasteWiseColors.forestCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: WasteWiseColors.forestBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 175,
                      width: double.infinity,
                      child: MediaImage(
                        url: featured['coverImageUrl'] as String?,
                        fallbackAsset: 'assets/images/sorting_bins_team.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              featured['title'] as String? ?? 'The 3-Bin Source Separation Model',
                              style: const TextStyle(
                                color: WasteWiseColors.naturalIvory,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: WasteWiseColors.naturalIvory,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: WasteWiseColors.midnightForest,
                              size: 26,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Exact Natural Ivory (#F5F5EF) Article Cards matching screenshot!
            ...rest.map((article) {
              return GestureDetector(
                onTap: () => _openArticleDetail(context, article),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: WasteWiseColors.naturalIvory,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      MediaImage(
                        url: article['coverImageUrl'] as String?,
                        fallbackAsset: 'assets/images/organic_waste.jpg',
                        width: 68,
                        height: 68,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              article['title'] as String? ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: WasteWiseColors.midnightForest,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${article['readTimeMinutes'] ?? 4} min read',
                              style: const TextStyle(
                                color: WasteWiseColors.charcoal,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: WasteWiseColors.charcoal),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _buildCampaignsList(AsyncValue<List<Map<String, dynamic>>> campaignsAsync) {
    final fmt = DateFormat('dd MMM yyyy');
    return campaignsAsync.when(
      loading: () => const LoadingState(message: 'Loading community campaigns...'),
      error: (e, _) => ErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(campaignsProvider),
      ),
      data: (campaigns) {
        if (campaigns.isEmpty) {
          return const EmptyState(
            icon: Icons.volunteer_activism_outlined,
            title: 'No active campaigns',
            subtitle: 'Community clean-up events will appear here.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 32),
          itemCount: campaigns.length,
          itemBuilder: (context, index) {
            final c = campaigns[index];
            final joined = c['isJoined'] == true;
            final start = DateTime.tryParse(c['startDate'] as String? ?? '');
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: WasteWiseColors.forestCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: WasteWiseColors.forestBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 135,
                    width: double.infinity,
                    child: MediaImage(
                      url: c['coverImageUrl'] as String?,
                      fallbackAsset: 'assets/images/wastewise_team.png',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c['title'] as String? ?? '',
                          style: const TextStyle(
                            color: WasteWiseColors.naturalIvory,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${c['location']} • ${start != null ? fmt.format(start) : 'Upcoming'}',
                          style: const TextStyle(color: WasteWiseColors.leafBright, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c['description'] as String? ?? '',
                          style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${c['participantsCount'] ?? 0} participants',
                              style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            SizedBox(
                              width: 150,
                              child: PrimaryButton(
                                height: 42,
                                label: joined ? 'Joined' : 'Join Campaign',
                                onPressed: joined
                                    ? null
                                    : () async {
                                        try {
                                          await ref.read(apiClientProvider).post('/campaigns/${c['id']}/join');
                                          ref.invalidate(campaignsProvider);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('You joined the clean-up campaign!')),
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                          }
                                        }
                                      },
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
          },
        );
      },
    );
  }

  void _openArticleDetail(BuildContext context, Map<String, dynamic> article) {
    showWasteWiseBottomSheet(
      context,
      title: article['title'] as String? ?? 'Guide',
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.65),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MediaImage(
                url: article['coverImageUrl'] as String?,
                fallbackAsset: 'assets/images/sorting_bins_team.png',
                width: double.infinity,
                height: 170,
                borderRadius: BorderRadius.circular(16),
              ),
              const SizedBox(height: 14),
              Text(
                article['summary'] as String? ?? '',
                style: const TextStyle(
                  color: WasteWiseColors.leafBright,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                article['content'] as String? ?? '',
                style: const TextStyle(
                  color: WasteWiseColors.naturalIvory,
                  fontSize: 14.5,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEnvironmentalReportSheet(BuildContext context) {
    final subjectCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String reportType = 'ILLEGAL_DUMPING';

    showWasteWiseBottomSheet(
      context,
      title: 'Report Environmental Issue',
      child: StatefulBuilder(
        builder: (ctx, setModalState) => Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: reportType,
              dropdownColor: WasteWiseColors.forestSurface,
              style: const TextStyle(color: WasteWiseColors.naturalIvory),
              decoration: const InputDecoration(labelText: 'Issue Type'),
              items: const [
                DropdownMenuItem(value: 'ILLEGAL_DUMPING', child: Text('Illegal Dumping')),
                DropdownMenuItem(value: 'WASTE_BURNING', child: Text('Open Waste Burning')),
                DropdownMenuItem(value: 'HAZARDOUS_SPILL', child: Text('Hazardous Spill')),
                DropdownMenuItem(value: 'OVERFLOWING_BIN', child: Text('Overflowing Community Bin')),
              ],
              onChanged: (v) => setModalState(() => reportType = v ?? 'ILLEGAL_DUMPING'),
            ),
            const SizedBox(height: 10),
            AppTextField(controller: subjectCtrl, labelText: 'Subject', hintText: 'Brief summary'),
            const SizedBox(height: 10),
            AppTextField(controller: locCtrl, labelText: 'Location', hintText: 'Neighbourhood or landmark'),
            const SizedBox(height: 10),
            AppTextField(controller: descCtrl, labelText: 'Details', hintText: 'Describe the issue...', maxLines: 3),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Submit Report',
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).post('/complaints', data: {
                    'category': 'ENVIRONMENTAL_REPORT',
                    'reportType': reportType,
                    'subject': subjectCtrl.text.trim().isEmpty ? 'Environmental Report' : subjectCtrl.text.trim(),
                    'locationText': locCtrl.text.trim(),
                    'description': descCtrl.text.trim().length < 10
                        ? 'Environmental issue reported via WasteWise mobile app.'
                        : descCtrl.text.trim(),
                  });
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Environmental report logged for authorities.')),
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
        ),
      ),
    );
  }
}
