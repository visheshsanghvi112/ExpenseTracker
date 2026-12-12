// lib/features/analytics/analytics_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/providers/expense_providers.dart';
import '../categories/categories_management_screen.dart';

enum AnalyticsTimeRange {
  thisMonth,
  lastMonth,
  last3Months,
  allTime,
}

final analyticsTimeRangeProvider = StateProvider<AnalyticsTimeRange>((ref) => AnalyticsTimeRange.thisMonth);

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  static final NumberFormat _currencyFmt = NumberFormat('#,##,###');
  static final Map<String, Color> _colorCache = {};

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF64748B);
    return _colorCache.putIfAbsent(hex, () {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    });
  }

  void _exportCsv(BuildContext context, List<TransactionModel> transactions) {
    final buffer = StringBuffer();
    buffer.writeln('Date,Type,Amount,Merchant,Category,Source,Account,Note');
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    for (final tx in transactions) {
      final dateStr = fmt.format(tx.date);
      buffer.writeln(
        '"$dateStr","${tx.type}",${tx.amount},"${tx.merchant ?? ''}","${tx.categoryId ?? ''}","${tx.source}","${tx.accountLast4 ?? ''}","${tx.note ?? ''}"',
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Export CSV', style: TextStyle(fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              buffer.toString(),
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy CSV'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: buffer.toString()));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('CSV copied to clipboard!')),
              );
              Navigator.pop(ctx);
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(analyticsTimeRangeProvider);
    final categories = ref.watch(categoriesProvider);
    final transactions = ref.watch(visibleTransactionsProvider);

    final Map<int, CategoryModel> categoryMap = {
      for (final c in categories)
        if (c.id != null) c.id!: c,
    };

    final now = DateTime.now();
    final filtered = transactions.where((tx) {
      if (range == AnalyticsTimeRange.thisMonth) {
        return tx.date.year == now.year && tx.date.month == now.month;
      } else if (range == AnalyticsTimeRange.lastMonth) {
        final lastMonthDate = DateTime(now.year, now.month - 1, 1);
        return tx.date.year == lastMonthDate.year && tx.date.month == lastMonthDate.month;
      } else if (range == AnalyticsTimeRange.last3Months) {
        return tx.date.isAfter(now.subtract(const Duration(days: 90)));
      }
      return true;
    }).toList();

    double totalDebit = 0.0;
    double totalCredit = 0.0;
    final Map<int, double> categorySpend = {};

    for (final tx in filtered) {
      if (tx.isDebit) {
        totalDebit += tx.effectiveAmount;
        final catKey = tx.categoryId ?? -1;
        categorySpend[catKey] = (categorySpend[catKey] ?? 0.0) + tx.effectiveAmount;
      } else {
        totalCredit += tx.amount;
      }
    }

    final totalSpend = totalDebit == 0 ? 1.0 : totalDebit;
    final sortedCatEntries = categorySpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Summary',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, color: Color(0xFF0F172A)),
            tooltip: 'Export CSV',
            onPressed: () => _exportCsv(context, filtered),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _rangeChip(ref, AnalyticsTimeRange.thisMonth, 'This Month'),
                  const SizedBox(width: 8),
                  _rangeChip(ref, AnalyticsTimeRange.lastMonth, 'Last Month'),
                  const SizedBox(width: 8),
                  _rangeChip(ref, AnalyticsTimeRange.last3Months, 'Last 90 Days'),
                  const SizedBox(width: 8),
                  _rangeChip(ref, AnalyticsTimeRange.allTime, 'All Time'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Minimal Spend vs Income Card
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              child: Container(
                key: ValueKey(range),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('SPENT', style: TextStyle(fontSize: 11, letterSpacing: 1, color: Color(0xFF94A3B8), fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('₹${_currencyFmt.format(totalDebit.round())}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                      ],
                    ),
                    Container(height: 36, width: 1, color: Colors.white12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('INCOME', style: TextStyle(fontSize: 11, letterSpacing: 1, color: Color(0xFF94A3B8), fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('₹${_currencyFmt.format(totalCredit.round())}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF34D399))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Minimal Category Breakdown (no external chart library)
            if (sortedCatEntries.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.pie_chart_outline_rounded, size: 34, color: Color(0xFF94A3B8)),
                    SizedBox(height: 10),
                    Text(
                      'No expenses in this period',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                    ),
                  ],
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'By Category',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 14),
                    ...sortedCatEntries.map((entry) {
                      final cat = categoryMap[entry.key] ??
                          const CategoryModel(name: 'Other', icon: '📦', color: '#64748B');
                      final ratio = (entry.value / totalSpend).clamp(0.0, 1.0);
                      final pct = (ratio * 100).toStringAsFixed(0);
                      final color = _parseColor(cat.color);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Text(cat.icon, style: const TextStyle(fontSize: 15)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    cat.name,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                                  ),
                                ),
                                Text('$pct% • ', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                                Text(
                                  '₹${_currencyFmt.format(entry.value.round())}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                tween: Tween<double>(end: ratio),
                                builder: (_, val, __) => LinearProgressIndicator(
                                  value: val,
                                  minHeight: 6,
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  valueColor: AlwaysStoppedAnimation<Color>(color),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            const SizedBox(height: 16),

            // Manage Categories
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.category_rounded, size: 18, color: Color(0xFF0F172A)),
                ),
                title: const Text('Manage Categories', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                subtitle: const Text('Edit auto-categorization keywords', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesManagementScreen())),
              ),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _rangeChip(WidgetRef ref, AnalyticsTimeRange r, String label) {
    final current = ref.watch(analyticsTimeRangeProvider);
    final isSelected = current == r;

    return Material(
      color: isSelected ? const Color(0xFF0F172A) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
        ),
      ),
      child: InkWell(
        onTap: () => ref.read(analyticsTimeRangeProvider.notifier).state = r,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}
