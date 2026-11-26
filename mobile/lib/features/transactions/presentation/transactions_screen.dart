import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../authentication/presentation/auth_provider.dart';

final transactionsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/transactions');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

final recoveryRecordsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final resp = await api.get('/recovery/records');
  return (resp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
});

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(transactionsProvider);
    final user = ref.watch(authProvider).user;
    final numFmt = NumberFormat('#,##0');
    final dateFmt = DateFormat('dd MMM yyyy');

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Transactions & Receipts'),
      body: WasteWiseBackground(
        child: txAsync.when(
          loading: () => const LoadingState(message: 'Loading transactions...'),
          error: (e, _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(transactionsProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No transactions yet',
                subtitle: 'Completed material trades and collector payouts appear here with verifiable receipts.',
              );
            }
            return RefreshIndicator(
              color: WasteWiseColors.leafBright,
              onRefresh: () async => ref.invalidate(transactionsProvider),
              child: ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final tx = items[index];
                  final created = DateTime.tryParse(tx['createdAt'] as String? ?? '');
                  final isSeller = tx['sellerId'] == user?.id;
                  final counterparty = isSeller
                      ? (tx['buyer']?['fullName'] as String? ?? 'Buyer')
                      : (tx['seller']?['fullName'] as String? ?? 'Seller');
                  final amount = (tx['totalAmount'] as num?)?.toDouble() ?? 0;

                  return TransactionCard(
                    code: tx['transactionCode'] as String? ?? '',
                    title: (tx['listing']?['title'] as String?) ?? 'Material Trade',
                    counterparty: counterparty,
                    amountText: '${tx['currency'] ?? 'XAF'} ${numFmt.format(amount)}',
                    paymentStatus: tx['paymentStatus'] as String? ?? 'PENDING',
                    dateText: created != null ? dateFmt.format(created) : '',
                    onTap: () => _showReceiptSheet(context, ref, tx, isSeller || (user?.isAdmin ?? false)),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  void _showReceiptSheet(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> tx,
    bool canConfirmPayment,
  ) {
    final isConfirmed = tx['paymentStatus'] == 'CONFIRMED';
    final numFmt = NumberFormat('#,##0');
    final cur = tx['currency'] ?? 'XAF';
    final refCtrl = TextEditingController();

    showWasteWiseBottomSheet(
      context,
      title: 'Receipt ${tx['transactionCode']}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReceiptRow('Material Subtotal', '$cur ${numFmt.format(tx['materialSubtotal'] ?? 0)}'),
          _ReceiptRow('Collection Fee', '$cur ${numFmt.format(tx['collectionFee'] ?? 0)}'),
          _ReceiptRow('Transport Fee', '$cur ${numFmt.format(tx['transportFee'] ?? 0)}'),
          const Divider(height: 22),
          _ReceiptRow('Total Amount', '$cur ${numFmt.format(tx['totalAmount'] ?? 0)}', bold: true),
          const SizedBox(height: 8),
          Text(
            'Payment Status: ${(tx['paymentStatus'] as String? ?? '').replaceAll('_', ' ')}',
            style: TextStyle(
              color: isConfirmed ? WasteWiseColors.leafBright : WasteWiseColors.warningAmber,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (!isConfirmed && canConfirmPayment) ...[
            const SizedBox(height: 16),
            AppTextField(
              controller: refCtrl,
              labelText: 'Payment Reference (e.g. Mobile Money / Bank Ref)',
              hintText: 'MOMO-123456',
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Confirm Payment Received',
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).post(
                    '/transactions/${tx['id']}/confirm-payment',
                    data: {'externalRef': refCtrl.text.trim()},
                  );
                  ref.invalidate(transactionsProvider);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Payment confirmed and receipt updated!')),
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

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _ReceiptRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: WasteWiseColors.sageGreen, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
          Text(
            value,
            style: TextStyle(
              color: bold ? WasteWiseColors.leafBright : WasteWiseColors.naturalIvory,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: bold ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }
}

class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recAsync = ref.watch(recoveryRecordsProvider);
    final user = ref.watch(authProvider).user;
    final canLog = user?.isRecycler == true ||
        user?.isCompostProducer == true ||
        user?.isCollector == true ||
        user?.isAdmin == true;

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: CustomAppBar(
        title: 'Resource Recovery',
        actions: [
          if (canLog)
            IconButton(
              onPressed: () => _showLogRecoverySheet(context, ref),
              icon: const Icon(Icons.add_circle_outline_rounded, color: WasteWiseColors.leafBright),
            ),
        ],
      ),
      body: WasteWiseBackground(
        child: recAsync.when(
          loading: () => const LoadingState(message: 'Loading recovery records...'),
          error: (e, _) => ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(recoveryRecordsProvider),
          ),
          data: (records) {
            if (records.isEmpty) {
              return const EmptyState(
                icon: Icons.eco_outlined,
                title: 'No recovery records yet',
                subtitle: 'Verified recycling, composting, and biogas outputs are tracked here.',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: records.length,
              itemBuilder: (context, index) {
                final r = records[index];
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
                              (r['outputProductName'] as String?) ??
                                  (r['recoveryMethod'] as String? ?? 'Recovery').replaceAll('_', ' '),
                              style: const TextStyle(
                                color: WasteWiseColors.naturalIvory,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Text(
                            (r['recoveryMethod'] as String? ?? '').replaceAll('_', ' '),
                            style: const TextStyle(color: WasteWiseColors.leafBright, fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${r['organisation']?['name'] ?? 'Verified Processor'} • Input: ${r['inputQuantityKg']} kg -> Output: ${r['outputQuantityKg']} kg',
                        style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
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

  void _showLogRecoverySheet(BuildContext context, WidgetRef ref) async {
    final catsResp = await ref.read(apiClientProvider).get('/waste/categories');
    final cats = (catsResp['data'] as List<dynamic>).cast<Map<String, dynamic>>();
    if (!context.mounted || cats.isEmpty) return;

    String selectedCatId = cats.first['id'] as String;
    String method = 'RECYCLING';
    final inCtrl = TextEditingController(text: '250');
    final outCtrl = TextEditingController(text: '230');
    final prodCtrl = TextEditingController(text: 'Recycled PET Flakes');

    showWasteWiseBottomSheet(
      context,
      title: 'Log Resource Recovery',
      child: StatefulBuilder(
        builder: (ctx, setModalState) => Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: selectedCatId,
              dropdownColor: WasteWiseColors.forestSurface,
              style: const TextStyle(color: WasteWiseColors.naturalIvory),
              decoration: const InputDecoration(labelText: 'Waste Category'),
              items: cats
                  .map((c) => DropdownMenuItem(value: c['id'] as String, child: Text(c['name'] as String)))
                  .toList(),
              onChanged: (v) => setModalState(() => selectedCatId = v ?? selectedCatId),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: method,
              dropdownColor: WasteWiseColors.forestSurface,
              style: const TextStyle(color: WasteWiseColors.naturalIvory),
              decoration: const InputDecoration(labelText: 'Recovery Method'),
              items: const [
                DropdownMenuItem(value: 'RECYCLING', child: Text('Recycling')),
                DropdownMenuItem(value: 'REUSE', child: Text('Reuse')),
                DropdownMenuItem(value: 'COMPOSTING', child: Text('Composting')),
                DropdownMenuItem(value: 'BIOGAS_PRODUCTION', child: Text('Biogas Production')),
              ],
              onChanged: (v) => setModalState(() => method = v ?? 'RECYCLING'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: AppTextField(controller: inCtrl, labelText: 'Input (kg)', hintText: '250', keyboardType: TextInputType.number)),
                const SizedBox(width: 10),
                Expanded(child: AppTextField(controller: outCtrl, labelText: 'Output (kg)', hintText: '230', keyboardType: TextInputType.number)),
              ],
            ),
            const SizedBox(height: 10),
            AppTextField(controller: prodCtrl, labelText: 'Recovered Product', hintText: 'rPET Flakes / Organic Compost'),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Save Recovery Record',
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).post('/recovery/records', data: {
                    'categoryId': selectedCatId,
                    'recoveryMethod': method,
                    'inputQuantityKg': double.tryParse(inCtrl.text) ?? 100,
                    'outputQuantityKg': double.tryParse(outCtrl.text) ?? 90,
                    'outputProductName': prodCtrl.text.trim(),
                  });
                  ref.invalidate(recoveryRecordsProvider);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Resource recovery recorded!')),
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
