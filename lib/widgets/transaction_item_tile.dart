// lib/widgets/transaction_item_tile.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../core/models/transaction_model.dart';
import '../core/models/category_model.dart';
import '../core/providers/expense_providers.dart';
import '../core/services/sms_service.dart';
import '../features/manual_entry/add_transaction_dialog.dart';
import '../features/transactions/split_expense_sheet.dart';

class TransactionItemTile extends ConsumerWidget {
  final TransactionModel transaction;
  final CategoryModel? resolvedCategory;
  final VoidCallback? onDelete;

  static final NumberFormat _wholeFmt = NumberFormat('#,##,###');
  static final NumberFormat _decimalFmt = NumberFormat('#,##,###.##');
  static final DateFormat _shortDateFmt = DateFormat('dd MMM');
  static final DateFormat _fullDateFmt = DateFormat('dd MMMM yyyy, hh:mm a');
  static final Map<String, Color> _colorCache = {};

  const TransactionItemTile({
    super.key,
    required this.transaction,
    this.resolvedCategory,
    this.onDelete,
  });

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF64748B);
    return _colorCache.putIfAbsent(hex, () {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    });
  }

  String _formatCompactAmount(double amount) {
    return amount % 1 == 0 ? _wholeFmt.format(amount.round()) : _decimalFmt.format(amount);
  }

  Future<void> _confirmMarkAsSpam(BuildContext sheetContext, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(sheetContext);
    final notifier = ref.read(transactionsProvider.notifier);
    String? rawSms = transaction.rawSms;
    if ((rawSms == null || rawSms.isEmpty) && transaction.id != null) {
      rawSms = await ref.read(transactionDaoProvider).getRawSmsById(transaction.id!);
    }
    final pattern = SmsService.extractSpamPatternFromRawSms(rawSms);
    if (!sheetContext.mounted) return;

    if (pattern == null) {
      Navigator.of(sheetContext).pop();
      await notifier.markTransactionAsSpam(transaction);
      messenger.showSnackBar(
        const SnackBar(content: Text('Marked as not an expense — won’t re-import')),
      );
      return;
    }

    final choice = await showDialog<String>(
      context: sheetContext,
      builder: (ctx) => AlertDialog(
        title: const Text('Not an Expense?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Text(
          'Hide this SMS permanently so it does not come back during rescans.\n\nDetected signature: "$pattern"',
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
    if (sheetContext.mounted) {
      Navigator.of(sheetContext).pop();
    }
    await notifier.markTransactionAsSpam(
      transaction,
      blockSimilar: choice == 'pattern',
      customPattern: pattern,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          choice == 'pattern'
              ? 'Blocked "$pattern" & removed false transaction'
              : 'Marked as not an expense — won’t re-import',
        ),
      ),
    );
  }

  void _openSplitSheet(BuildContext context, CategoryModel? category) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SplitExpenseSheet(
        transaction: transaction,
        category: category,
      ),
    );
  }

  void _showDetailSheet(BuildContext context, WidgetRef ref, CategoryModel? category) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: _parseColor(category?.color).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        category?.icon ?? '💳',
                        style: const TextStyle(fontSize: 26),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            transaction.merchant ?? (category?.name ?? 'Expense'),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            category?.name ?? 'Uncategorized',
                            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${transaction.isDebit ? '-' : '+'}₹${_decimalFmt.format(transaction.amount)}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: transaction.isDebit ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(color: Color(0xFFE2E8F0)),
                const SizedBox(height: 10),

                _detailRow('Date & Time', _fullDateFmt.format(transaction.date)),
                _detailRow('Source', transaction.source == TransactionSource.sms ? 'SMS Inbox (Auto-parsed)' : 'Manual Entry'),
                if (transaction.isSplit)
                  _detailRow(
                    'Your Share',
                    '₹${_decimalFmt.format(transaction.effectiveAmount)} (Paid ₹${_decimalFmt.format(transaction.amount)})',
                  ),
                if (transaction.accountLast4 != null)
                  _detailRow('Account / Card', '•••• ${transaction.accountLast4}'),
                if (transaction.availableBalance != null)
                  _detailRow('Available Bal Snapshot', '₹${_decimalFmt.format(transaction.availableBalance)}'),
                if (transaction.note != null && transaction.note!.isNotEmpty)
                  _detailRow('Note', transaction.note!),
                if (transaction.source == TransactionSource.sms && transaction.id != null)
                  FutureBuilder<String?>(
                    future: transaction.rawSms != null
                        ? Future<String?>.value(transaction.rawSms)
                        : ref.read(transactionDaoProvider).getRawSmsById(transaction.id!),
                    builder: (context, snapshot) {
                      final raw = snapshot.data;
                      if (raw == null || raw.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          const Text('Original SMS Payload', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                          const SizedBox(height: 4),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Text(
                              raw,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.4),
                            ),
                          ),
                        ],
                      );
                    },
                  )
                else if (transaction.rawSms != null && transaction.rawSms!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Original SMS Payload', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      transaction.rawSms!,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF475569), height: 1.4),
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0F172A),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => AddTransactionBottomSheet(initialTransaction: transaction),
                          );
                        },
                      ),
                    ),
                    if (transaction.isDebit && transaction.id != null) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.call_split_rounded, size: 18),
                          label: Text(transaction.isSplit ? 'Edit Split' : 'Split'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF4338CA),
                            side: const BorderSide(color: Color(0xFFC7D2FE)),
                            backgroundColor: const Color(0xFFEEF2FF),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            _openSplitSheet(context, category);
                          },
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Delete'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFEE2E2),
                          foregroundColor: const Color(0xFFDC2626),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          onDelete?.call();
                        },
                      ),
                    ),
                  ],
                ),
                if (transaction.source == TransactionSource.sms) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      icon: const Icon(Icons.report_gmailerrorred_outlined, size: 18),
                      label: const Text(
                        'Not an Expense (Ignore / Mark Spam)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFB91C1C),
                        backgroundColor: const Color(0xFFFEF2F2),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _confirmMarkAsSpam(context, ref),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _detailRow(String title, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          Text(val, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    CategoryModel? category = resolvedCategory;
    if (category == null && transaction.categoryId != null) {
      final categories = ref.watch(categoriesProvider);
      for (final c in categories) {
        if (c.id == transaction.categoryId) {
          category = c;
          break;
        }
      }
      category ??= const CategoryModel(name: 'Other', icon: '📦', color: '#64748B');
    }

    final catColor = _parseColor(category?.color);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
        child: InkWell(
          onTap: () => _showDetailSheet(context, ref, category),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
          children: [
            // Category Icon Badge
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                category?.icon ?? '💳',
                style: const TextStyle(fontSize: 20),
              ),
            ),
            const SizedBox(width: 12),

            // Merchant / Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.merchant ?? (category?.name ?? 'Expense'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  if (transaction.isSplit) ...[
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFC7D2FE)),
                      ),
                      child: Text(
                        'Your share ₹${_formatCompactAmount(transaction.effectiveAmount)} · Paid ₹${_formatCompactAmount(transaction.amount)}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4338CA),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: transaction.source == TransactionSource.sms
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: transaction.source == TransactionSource.sms
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFFEDD5),
                          ),
                        ),
                        child: Text(
                          transaction.source == TransactionSource.sms ? 'SMS' : 'MANUAL',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: transaction.source == TransactionSource.sms
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFEA580C),
                          ),
                        ),
                      ),
                      Text(
                        _shortDateFmt.format(transaction.date),
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                      ),
                      if (transaction.isDebit && transaction.id != null)
                        Material(
                          color: transaction.isSplit ? const Color(0xFFEEF2FF) : const Color(0xFFF8FAFC),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                            side: BorderSide(
                              color: transaction.isSplit ? const Color(0xFFC7D2FE) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _openSplitSheet(context, category),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.call_split_rounded,
                                    size: 11,
                                    color: transaction.isSplit ? const Color(0xFF4338CA) : const Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    transaction.isSplit ? 'Split ✓' : 'Split',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: transaction.isSplit ? const Color(0xFF4338CA) : const Color(0xFF475569),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // Amount
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${transaction.isDebit ? '-' : '+'}₹${_wholeFmt.format(transaction.amount.round())}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: transaction.isDebit ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  category?.name ?? 'Other',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }
}
