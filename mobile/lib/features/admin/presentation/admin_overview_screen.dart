import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';

final adminDashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/admin/dashboard');
  return resp['data'] as Map<String, dynamic>;
});

final adminUsersProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/admin/users');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(adminDashboardProvider);
    final usersAsync = ref.watch(adminUsersProvider);

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Admin Governance'),
      body: WasteWiseBackground(
        child: dashAsync.when(
          loading: () => const LoadingState(message: 'Loading platform governance metrics...'),
          error: (e, _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(adminDashboardProvider),
          ),
          data: (data) {
            final summary = (data['summary'] as Map<String, dynamic>?) ?? {};
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.9,
                  children: [
                    ImpactMetricCard(
                      icon: Icons.people_outline_rounded,
                      value: '${summary['totalUsers'] ?? 0}',
                      label: 'Total Users',
                    ),
                    ImpactMetricCard(
                      icon: Icons.verified_user_outlined,
                      value: '${summary['pendingVerifications'] ?? 0}',
                      label: 'Pending Orgs',
                    ),
                    ImpactMetricCard(
                      icon: Icons.inventory_2_outlined,
                      value: '${summary['totalListings'] ?? 0}',
                      label: 'Waste Listings',
                    ),
                    ImpactMetricCard(
                      icon: Icons.gavel_outlined,
                      value: '${summary['openDisputes'] ?? 0}',
                      label: 'Open Disputes',
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const SectionHeader(title: 'Registered Stakeholders'),
                const SizedBox(height: 12),
                usersAsync.when(
                  loading: () => const LoadingState(),
                  error: (e, _) => Text(e.toString(), style: const TextStyle(color: WasteWiseColors.errorMuted)),
                  data: (users) => Column(
                    children: users.map((u) {
                      final active = u['status'] == 'ACTIVE';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: WasteWiseColors.forestCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: WasteWiseColors.forestBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u['fullName'] as String? ?? '',
                                    style: const TextStyle(
                                      color: WasteWiseColors.naturalIvory,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${u['email']} • ${u['status']}',
                                    style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                final nextStatus = active ? 'SUSPENDED' : 'ACTIVE';
                                await ref.read(apiClientProvider).patch(
                                  '/admin/users/${u['id']}/status',
                                  data: {'status': nextStatus},
                                );
                                ref.invalidate(adminUsersProvider);
                              },
                              child: Text(
                                active ? 'Suspend' : 'Activate',
                                style: TextStyle(
                                  color: active ? WasteWiseColors.warningAmber : WasteWiseColors.leafBright,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
