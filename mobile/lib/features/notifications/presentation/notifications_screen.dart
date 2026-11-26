import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_logo.dart';

final notificationsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/notifications');
  return ((resp['data']['items'] as List<dynamic>?) ?? []).cast<Map<String, dynamic>>();
});

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifAsync = ref.watch(notificationsProvider);
    final fmt = DateFormat('dd MMM, HH:mm');

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: CustomAppBar(
        title: 'Notifications',
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(apiClientProvider).patch('/notifications/read-all');
              ref.invalidate(notificationsProvider);
            },
            child: const Text('Mark all', style: TextStyle(color: WasteWiseColors.leafBright, fontSize: 13)),
          ),
        ],
      ),
      body: WasteWiseBackground(
        child: notifAsync.when(
          loading: () => const LoadingState(message: 'Loading notifications...'),
          error: (e, _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(notificationsProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'All caught up',
                subtitle: 'Collection updates, waste matches, and payment confirmations appear here.',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final n = items[index];
                final read = n['isRead'] == true;
                final dt = DateTime.tryParse(n['createdAt'] as String? ?? '');
                return GestureDetector(
                  onTap: () async {
                    if (!read) {
                      await ref.read(apiClientProvider).patch('/notifications/${n['id']}/read');
                      ref.invalidate(notificationsProvider);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: read ? WasteWiseColors.forestCard.withValues(alpha: 0.65) : WasteWiseColors.forestCardElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: read ? WasteWiseColors.forestBorder : WasteWiseColors.leafBright.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          read ? Icons.notifications_outlined : Icons.notifications_active_rounded,
                          color: read ? WasteWiseColors.sageGreen : WasteWiseColors.leafBright,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n['title'] as String? ?? '',
                                style: const TextStyle(
                                  color: WasteWiseColors.naturalIvory,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                n['body'] as String? ?? '',
                                style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
                              ),
                              if (dt != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  fmt.format(dt),
                                  style: const TextStyle(color: WasteWiseColors.textMuted, fontSize: 11.5),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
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
