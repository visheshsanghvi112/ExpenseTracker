// lib/features/analytics/analytics_screen.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/providers/expense_providers.dart';
import '../categories/categories_management_screen.dart';
import '../settings/ignored_senders_screen.dart';
import '../tools/sms_tester_dialog.dart';
import '../../widgets/weekly_spend_chart.dart';

enum AnalyticsTimeRange {
  thisMonth,
  lastMonth,
  last3Months,
  allTime,
}

final analyticsTimeRangeProvider = StateProvider<AnalyticsTimeRange>((ref) => AnalyticsTimeRange.thisMonth);

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF64748B);
    final clean = hex.replaceAll('#', '');
    return Color(int.parse('FF$clean', radix: 16));
  }

  void _exportCsv(BuildContext context, List<TransactionModel> transactions) {
    final buffer = StringBuffer();
    buffer.writeln('Date,Type,Amount,Merchant,Category,Source,Account,Reimbursable,OwedByFriend,Note');
    for (final tx in transactions) {
      final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(tx.date);
      buffer.writeln(
        '"$dateStr","${tx.type}",${tx.amount},"${tx.merchant ?? ''}","${tx.categoryId ?? ''}","${tx.source}","${tx.accountLast4 ?? ''}",${tx.isReimbursable},${tx.isOwedByFriend},"${tx.note ?? ''}"',
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Exported Transactions CSV', style: TextStyle(fontWeight: FontWeight.w700)),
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

  void _exportRawSmsDataset(BuildContext context, WidgetRef ref) async {
    final smsService = ref.read(smsServiceProvider);
    final jsonStr = await smsService.exportRawSmsJson();

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.download_rounded, color: Color(0xFF0F172A)),
            SizedBox(width: 8),
            Text('Raw SMS Dataset JSON', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Complete raw SMS dataset exported directly from device inbox:',
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              Container(
                height: 200,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    jsonStr,
                    style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                  ),
                ),
              ),
            ],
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
            label: const Text('Copy Dataset JSON'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: jsonStr));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Raw SMS Dataset copied to clipboard!')),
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
    final transactions = ref.watch(transactionsProvider);

    final now = DateTime.now();

    // Filter transactions based on selected Time Range
    final filtered = transactions.where((tx) {
      if (range == AnalyticsTimeRange.thisMonth) {
        return tx.date.year == now.year && tx.date.month == now.month;
      } else if (range == AnalyticsTimeRange.lastMonth) {
        final lastMonthDate = DateTime(now.year, now.month - 1, 1);
        return tx.date.year == lastMonthDate.year && tx.date.month == lastMonthDate.month;
      } else if (range == AnalyticsTimeRange.last3Months) {
        final threeMonthsAgo = now.subtract(const Duration(days: 90));
        return tx.date.isAfter(threeMonthsAgo);
      }
      return true; // allTime
    }).toList();

    double totalDebit = 0.0;
    double totalCredit = 0.0;
    double reimbursableTotal = 0.0;
    double owedTotal = 0.0;

    final Map<int, double> categorySpend = {};
    final Map<String, double> merchantSpend = {};

    for (final tx in filtered) {
      if (tx.isDebit) {
        totalDebit += tx.amount;
        if (tx.isReimbursable) reimbursableTotal += tx.amount;
        if (tx.isOwedByFriend) owedTotal += tx.amount;

        final catKey = tx.categoryId ?? -1;
        categorySpend[catKey] = (categorySpend[catKey] ?? 0.0) + tx.amount;

        final mName = (tx.merchant != null && tx.merchant!.trim().isNotEmpty)
            ? tx.merchant!.trim()
            : 'Other Expense';
        merchantSpend[mName] = (merchantSpend[mName] ?? 0.0) + tx.amount;
      } else {
        totalCredit += tx.amount;
      }
    }

    final totalSpend = totalDebit == 0 ? 1.0 : totalDebit;

    final sortedCatEntries = categorySpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final sortedMerchants = merchantSpend.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Analytics & Insights',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded, color: Color(0xFF0F172A)),
            tooltip: 'Export Raw SMS Dataset',
            onPressed: () => _exportRawSmsDataset(context, ref),
          ),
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
            // Time Range Selector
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
                  _rangeChip(ref, AnalyticsTimeRange.allTime, 'All Time (${transactions.length})'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // High Level Spend Summary Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.15),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TOTAL EXPENSE', style: TextStyle(fontSize: 11, letterSpacing: 1, color: Color(0xFF94A3B8), fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('₹${NumberFormat('#,##,###').format(totalDebit.round())}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
                        ],
                      ),
                      Container(height: 38, width: 1, color: Colors.white12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TOTAL INCOME', style: TextStyle(fontSize: 11, letterSpacing: 1, color: Color(0xFF94A3B8), fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('₹${NumberFormat('#,##,###').format(totalCredit.round())}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF34D399))),
                        ],
                      ),
                    ],
                  ),
                  if (reimbursableTotal > 0 || owedTotal > 0) ...[
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white12),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (reimbursableTotal > 0)
                          Row(
                            children: [
                              const Icon(Icons.business_center_outlined, size: 14, color: Color(0xFF60A5FA)),
                              const SizedBox(width: 4),
                              Text('Office Claim: ₹${NumberFormat('#,##,###').format(reimbursableTotal.round())}', style: const TextStyle(fontSize: 11, color: Color(0xFF60A5FA), fontWeight: FontWeight.w700)),
                            ],
                          ),
                        if (owedTotal > 0)
                          Row(
                            children: [
                              const Icon(Icons.people_outline, size: 14, color: Color(0xFFC084FC)),
                              const SizedBox(width: 4),
                              Text('Friends Owed: ₹${NumberFormat('#,##,###').format(owedTotal.round())}', style: const TextStyle(fontSize: 11, color: Color(0xFFC084FC), fontWeight: FontWeight.w700)),
                            ],
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Weekly Trend Bar Chart
            WeeklySpendChart(transactions: filtered),
            const SizedBox(height: 16),

            // Key Metrics Summary Cards
            Builder(
              builder: (context) {
                final debitCount = filtered.where((t) => t.isDebit).length;
                final creditCount = filtered.where((t) => t.isCredit).length;
                final avgDebit = debitCount > 0 ? (totalDebit / debitCount) : 0.0;
                final maxTx = filtered.where((t) => t.isDebit).isEmpty
                    ? 0.0
                    : filtered.where((t) => t.isDebit).map((t) => t.amount).reduce((a, b) => a > b ? a : b);

                return Container(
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
                        'Spending Highlights',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _metricBox('Avg Expense', '₹${NumberFormat('#,##,###').format(avgDebit.round())}', Icons.analytics_outlined, const Color(0xFF0F172A)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _metricBox('Highest Spend', '₹${NumberFormat('#,##,###').format(maxTx.round())}', Icons.arrow_upward_rounded, const Color(0xFFDC2626)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _metricBox('Debits Count', '$debitCount txns', Icons.remove_circle_outline, const Color(0xFFEF4444)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _metricBox('Credits Count', '$creditCount txns', Icons.add_circle_outline, const Color(0xFF16A34A)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // Category Pie / Donut Chart
            if (sortedCatEntries.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Category Breakdown',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 180,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 42,
                          sections: sortedCatEntries.take(6).map((entry) {
                            final catId = entry.key;
                            final amount = entry.value;
                            final cat = categories.firstWhere(
                              (c) => c.id == catId,
                              orElse: () => const CategoryModel(name: 'Other', icon: '📦', color: '#64748B'),
                            );
                            final color = _parseColor(cat.color);
                            final pct = (amount / totalSpend * 100).round();

                            return PieChartSectionData(
                              color: color,
                              value: amount,
                              title: '${cat.icon}\n$pct%',
                              radius: 46,
                              titleStyle: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...sortedCatEntries.take(5).map((entry) {
                      final catId = entry.key;
                      final amount = entry.value;
                      final cat = categories.firstWhere(
                        (c) => c.id == catId,
                        orElse: () => const CategoryModel(name: 'Other', icon: '📦', color: '#64748B'),
                      );
                      final pct = ((amount / totalSpend) * 100).toStringAsFixed(1);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Text(cat.icon, style: const TextStyle(fontSize: 16)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(cat.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                            ),
                            Text('$pct% • ', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            Text('₹${NumberFormat('#,##,###').format(amount.round())}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Top Merchants Leaderboard
            if (sortedMerchants.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Top Merchants & Spends',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 14),
                    ...sortedMerchants.take(7).toList().asMap().entries.map((item) {
                      final idx = item.key;
                      final entry = item.value;
                      final rankIcon = idx == 0 ? '🥇' : idx == 1 ? '🥈' : idx == 2 ? '🥉' : '${idx + 1}.';

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: Text(rankIcon, style: const TextStyle(fontSize: 14)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                entry.key,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '₹${NumberFormat('#,##,###').format(entry.value.round())}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Settings & Tools
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Preferences & Tools', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.category_rounded, size: 18, color: Color(0xFF0F172A)),
                    ),
                    title: const Text('Manage Categories', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    subtitle: const Text('Add, edit, or customize auto-categorizer rules', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesManagementScreen())),
                  ),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.block_rounded, size: 18, color: Color(0xFFDC2626)),
                    ),
                    title: const Text('Ignored SMS Senders', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    subtitle: const Text('Exclude spam or personal senders from sync', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const IgnoredSendersScreen())),
                  ),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.science_rounded, size: 18, color: Color(0xFF2563EB)),
                    ),
                    title: const Text('SMS Parser Sandbox Tester', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    subtitle: const Text('Paste real bank SMS to debug regex accuracy', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                    onTap: () => showDialog(context: context, builder: (_) => const SmsTesterDialog()),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _metricBox(String title, String val, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
            ],
          ),
          const SizedBox(height: 6),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _rangeChip(WidgetRef ref, AnalyticsTimeRange r, String label) {
    final current = ref.watch(analyticsTimeRangeProvider);
    final isSelected = current == r;

    return GestureDetector(
      onTap: () => ref.read(analyticsTimeRangeProvider.notifier).state = r,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.12),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}
