// lib/features/transactions/transaction_review_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/transaction_model.dart';
import '../../core/providers/expense_providers.dart';

class TransactionReviewSheet extends ConsumerWidget {
  final TransactionModel transaction;

  const TransactionReviewSheet({super.key, required this.transaction});

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF64748B);
    final clean = hex.replaceAll('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final merchantCtrl = TextEditingController(text: transaction.merchant ?? '');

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
                  child: Text(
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
            controller: merchantCtrl,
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
                    merchant: merchantCtrl.text.trim().isEmpty ? transaction.merchant : merchantCtrl.text.trim(),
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
          // Skip / Dismiss without categorizing
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF94A3B8),
              ),
              icon: const Icon(Icons.skip_next_rounded, size: 16),
              label: const Text('Skip – Keep as Other', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              onPressed: () {
                final updated = transaction.copyWith(needsReview: false);
                ref.read(transactionsProvider.notifier).updateTransaction(updated);
                Navigator.pop(context);
              },
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
