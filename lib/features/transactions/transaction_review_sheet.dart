// lib/features/transactions/transaction_review_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/transaction_model.dart';
import '../../core/providers/expense_providers.dart';
import '../../core/services/sms_service.dart';

class TransactionReviewSheet extends ConsumerStatefulWidget {
  final TransactionModel transaction;

  const TransactionReviewSheet({super.key, required this.transaction});

  @override
  ConsumerState<TransactionReviewSheet> createState() => _TransactionReviewSheetState();
}

class _TransactionReviewSheetState extends ConsumerState<TransactionReviewSheet> {
  late final TextEditingController _merchantCtrl;

  @override
  void initState() {
    super.initState();
    _merchantCtrl = TextEditingController(text: widget.transaction.merchant ?? '');
  }

  @override
  void dispose() {
    _merchantCtrl.dispose();
    super.dispose();
  }

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF64748B);
    final clean = hex.replaceAll('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    final transaction = widget.transaction;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.help_outline_rounded, color: Color(0xFFEA580C), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Categorize Transaction',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Transaction summary info
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: (transaction.rawSms == null && transaction.id != null)
                        ? FutureBuilder<String?>(
                            future: ref.read(transactionDaoProvider).getRawSmsById(transaction.id!),
                            builder: (_, snap) => Text(
                              snap.data ?? transaction.merchant ?? 'SMS Expense',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.4),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        : Text(
                            transaction.rawSms ?? transaction.merchant ?? 'SMS Expense',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.4),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '₹${NumberFormat('#,##,###').format(transaction.amount.round())}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Custom Merchant Name
            TextFormField(
              controller: _merchantCtrl,
              decoration: InputDecoration(
                labelText: 'Clean Merchant Name (Optional)',
                hintText: 'e.g. Swiggy, Tea Stall, Friend',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF0F172A), width: 1.5)),
              ),
            ),
            const SizedBox(height: 14),

            const Text('Pick Category', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
            const SizedBox(height: 8),

            // Fast Grid of Categories
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((cat) {
                final color = _parseColor(cat.color);
                final isSelected = transaction.categoryId == cat.id;

                return InkWell(
                  onTap: () {
                    final updated = transaction.copyWith(
                      categoryId: cat.id,
                      merchant: _merchantCtrl.text.trim().isEmpty ? transaction.merchant : _merchantCtrl.text.trim(),
                      needsReview: false,
                    );
                    ref.read(transactionsProvider.notifier).updateTransaction(updated);
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Categorized as ${cat.name}!')),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? color.withValues(alpha: 0.15) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSelected ? color : const Color(0xFFE2E8F0), width: 1.5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(cat.icon, style: const TextStyle(fontSize: 14)),
                        const SizedBox(width: 6),
                        Text(cat.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            // Skip or Mark as Not Expense / Spam
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                    ),
                    icon: const Icon(Icons.skip_next_rounded, size: 16),
                    label: const Text('Skip – Keep', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    onPressed: () {
                      final updated = transaction.copyWith(needsReview: false);
                      ref.read(transactionsProvider.notifier).updateTransaction(updated);
                      Navigator.pop(context);
                    },
                  ),
                ),
                if (transaction.source == TransactionSource.sms)
                  Expanded(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                      ),
                      icon: const Icon(Icons.block_rounded, size: 16),
                      label: const Text('Not Expense', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final notifier = ref.read(transactionsProvider.notifier);
                        String? rawSms = transaction.rawSms;
                        if ((rawSms == null || rawSms.isEmpty) && transaction.id != null) {
                          rawSms = await ref.read(transactionDaoProvider).getRawSmsById(transaction.id!);
                        }
                        final pat = SmsService.extractSpamPatternFromRawSms(rawSms);
                        if (!context.mounted) return;

                        bool blockSimilar = false;
                        if (pat != null) {
                          final choice = await showDialog<String>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Not an Expense?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                              content: Text(
                                'Hide this SMS permanently so it does not return on rescan.\n\nDetected signature: "$pat"',
                                style: const TextStyle(fontSize: 13, height: 1.4),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop('cancel'),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop('single'),
                                  child: const Text('This SMS only'),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => Navigator.of(ctx).pop('pattern'),
                                  child: const Text('Block similar'),
                                ),
                              ],
                            ),
                          );
                          if (choice == null || choice == 'cancel') return;
                          blockSimilar = choice == 'pattern';
                        }

                        if (context.mounted) Navigator.pop(context);
                        await notifier.markTransactionAsSpam(
                          transaction,
                          blockSimilar: blockSimilar,
                          customPattern: pat,
                        );
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              blockSimilar && pat != null
                                  ? 'Blocked "$pat" & removed false transactions'
                                  : 'Removed & marked as not an expense',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}
