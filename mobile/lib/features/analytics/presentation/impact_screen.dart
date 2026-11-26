import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';

final impactAnalyticsProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, period) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/analytics/impact', queryParameters: {'period': period});
  return resp['data'] as Map<String, dynamic>;
});

/// Exact Screen 12 from reference screenshot: "Our Impact"
class ImpactScreen extends ConsumerStatefulWidget {
  const ImpactScreen({super.key});

  @override
  ConsumerState<ImpactScreen> createState() => _ImpactScreenState();
}

class _ImpactScreenState extends ConsumerState<ImpactScreen> {
  String _period = 'year';

  String get _periodLabel => _period == 'month'
      ? 'This Month'
      : _period == 'all'
          ? 'All Time'
          : 'This Year';

  @override
  Widget build(BuildContext context) {
    final impactAsync = ref.watch(impactAnalyticsProvider(_period));

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Our Impact'),
      body: WasteWiseBackground(
        child: SafeArea(
          top: false,
          child: impactAsync.when(
            loading: () => const LoadingState(message: 'Computing verified environmental impact...'),
            error: (e, _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(impactAnalyticsProvider(_period)),
            ),
            data: (data) {
              final q = (data['quantities'] as Map<String, dynamic>?) ?? {};
              final counts = (data['counts'] as Map<String, dynamic>?) ?? {};
              final trends = ((data['monthlyTrend'] as List<dynamic>?) ?? [])
                  .cast<Map<String, dynamic>>();

              final maxY = trends.fold<double>(
                5,
                (prev, el) => ((el['tonnes'] as num?)?.toDouble() ?? 0) > prev
                    ? ((el['tonnes'] as num).toDouble() * 1.25)
                    : prev,
              );

              return RefreshIndicator(
                color: WasteWiseColors.leafBright,
                onRefresh: () async => ref.invalidate(impactAnalyticsProvider(_period)),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  children: [
                    // Period Selector Pill aligned right (exact screenshot match)
                    Align(
                      alignment: Alignment.centerRight,
                      child: PopupMenuButton<String>(
                        color: WasteWiseColors.forestSurface,
                        onSelected: (v) => setState(() => _period = v),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'month', child: Text('This Month')),
                          PopupMenuItem(value: 'year', child: Text('This Year')),
                          PopupMenuItem(value: 'all', child: Text('All Time')),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: WasteWiseColors.forestCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: WasteWiseColors.forestBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _periodLabel,
                                style: const TextStyle(
                                  color: WasteWiseColors.naturalIvory,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: WasteWiseColors.sageGreen),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Leaf Emblem + Editorial Community Message (exact screenshot match)
                    Row(
                      children: [
                        const WasteWiseLogo(size: 40),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'Together, we are creating a cleaner and greener community.',
                            style: TextStyle(
                              color: WasteWiseColors.naturalIvory,
                              fontSize: 15,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // 2x2 Impact Metrics Grid (exact match to screenshot)
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.95,
                      children: [
                        ImpactMetricCard(
                          icon: Icons.recycling_rounded,
                          value: '${q['totalWasteCollectedTonnes'] ?? 0} tonnes',
                          label: 'Waste Collected',
                        ),
                        ImpactMetricCard(
                          icon: Icons.eco_rounded,
                          value: '${q['materialsRecycledTonnes'] ?? 0} tonnes',
                          label: 'Materials Recycled',
                        ),
                        ImpactMetricCard(
                          icon: Icons.spa_outlined,
                          value: '${q['organicRecoveredTonnes'] ?? 0} tonnes',
                          label: 'Organic Recovered',
                        ),
                        ImpactMetricCard(
                          icon: Icons.delete_outline_rounded,
                          value: '${q['residualDisposedTonnes'] ?? 0} tonnes',
                          label: 'Properly Disposed',
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Waste Recovered (tonnes) Bar Chart Card (exact match to screenshot)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: WasteWiseColors.forestCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: WasteWiseColors.forestBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Waste Recovered (tonnes)',
                            style: TextStyle(
                              color: WasteWiseColors.naturalIvory,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 190,
                            child: BarChart(
                              BarChartData(
                                maxY: maxY,
                                gridData: FlGridData(
                                  show: true,
                                  drawVerticalLine: false,
                                  getDrawingHorizontalLine: (_) => FlLine(
                                    color: WasteWiseColors.forestBorder.withValues(alpha: 0.6),
                                    strokeWidth: 1,
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                titlesData: FlTitlesData(
                                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 32,
                                      getTitlesWidget: (val, _) => Text(
                                        val.toStringAsFixed(0),
                                        style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 11),
                                      ),
                                    ),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      getTitlesWidget: (val, _) {
                                        final i = val.toInt();
                                        if (i < 0 || i >= trends.length) return const SizedBox.shrink();
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 6),
                                          child: Text(
                                            trends[i]['month'] as String? ?? '',
                                            style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 11.5),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                barGroups: List.generate(trends.length, (i) {
                                  final tonnes = (trends[i]['tonnes'] as num?)?.toDouble() ?? 0;
                                  return BarChartGroupData(
                                    x: i,
                                    barRods: [
                                      BarChartRodData(
                                        toY: tonnes,
                                        width: 18,
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                        gradient: const LinearGradient(
                                          colors: [WasteWiseColors.leafStart, WasteWiseColors.richEmerald],
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Verified Participants & Organisations Strip
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: WasteWiseColors.forestCard.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: WasteWiseColors.forestBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _CounterCol(label: 'Participants', value: '${counts['activeParticipants'] ?? 0}'),
                          _CounterCol(label: 'Organisations', value: '${counts['participatingOrganisations'] ?? 0}'),
                          _CounterCol(label: 'Deliveries', value: '${counts['totalDeliveries'] ?? 0}'),
                        ],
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
}

class _CounterCol extends StatelessWidget {
  final String label;
  final String value;

  const _CounterCol({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: WasteWiseColors.leafBright,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12)),
      ],
    );
  }
}
