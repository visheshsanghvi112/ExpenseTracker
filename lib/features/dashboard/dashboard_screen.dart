// lib/features/dashboard/dashboard_screen.dart

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/category_model.dart';
import '../../core/providers/expense_providers.dart';
import '../manual_entry/add_transaction_dialog.dart';
import '../onboarding/permission_card.dart';
import '../settings/settings_screen.dart';
import '../transactions/transaction_review_sheet.dart';
import '../../widgets/transaction_item_tile.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static final NumberFormat _currencyFmt = NumberFormat('#,##,###');
  static final DateFormat _monthYearFmt = DateFormat('MMMM yyyy');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(monthlySummaryProvider);
    final transactions = ref.watch(visibleTransactionsProvider);
    final categories = ref.watch(categoriesProvider);
    final isPureManual = ref.watch(isPureManualModeProvider);

    final Map<int, CategoryModel> categoryMap = {
      for (final c in categories)
        if (c.id != null) c.id!: c,
    };

    final recentTransactions = transactions.take(12).toList();
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = daysInMonth - now.day;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Text(
              'SpendTrace',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          if (!kIsWeb) ...[
            // Manual / SMS Mode Toggle
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Material(
                color: isPureManual ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: () => ref.read(isPureManualModeProvider.notifier).setManualMode(!isPureManual),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          isPureManual ? Icons.edit_note_rounded : Icons.sms_rounded,
                          size: 14,
                          color: isPureManual ? Colors.white : const Color(0xFF0F172A),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isPureManual ? 'Manual' : 'SMS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isPureManual ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Scoped SMS Sync Button (rebuilds only this icon during sync progress)
            if (!isPureManual)
              Consumer(
                builder: (context, ref, _) {
                  final isSyncing = ref.watch(syncStatusProvider.select((s) => s.isSyncing));
                  return GestureDetector(
                    onLongPress: isSyncing
                        ? null
                        : () => askAndRequestSmsPermission(context, ref, fullRescan: true),
                    child: IconButton(
                      icon: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: isSyncing
                            ? const SizedBox(
                                key: ValueKey('syncing'),
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF0F172A)),
                              )
                            : Container(
                                key: const ValueKey('idle'),
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.sync_rounded, color: Color(0xFF0F172A), size: 20),
                              ),
                      ),
                      tooltip: 'Sync SMS (Hold for Full Rescan)',
                      onPressed: isSyncing ? null : () => askAndRequestSmsPermission(context, ref),
                    ),
                  );
                },
              ),
          ],
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Color(0xFF0F172A), size: 22),
            tooltip: 'Settings & SMS Capture',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (!kIsWeb && !isPureManual) {
            await askAndRequestSmsPermission(context, ref);
          }
        },
        color: const Color(0xFF0F172A),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Clean Ask-User SMS Permission Card
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: const PermissionCard(),
              ),

              // Scoped Live Sync Progress Card (only rebuilds itself during sync ticks)
              if (!kIsWeb && !isPureManual)
                Consumer(
                  builder: (context, ref, _) {
                    final syncStatus = ref.watch(syncStatusProvider);
                    return AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: !syncStatus.isSyncing
                          ? const SizedBox.shrink()
                          : Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.cloud_sync_rounded, size: 18, color: Color(0xFF2563EB)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          syncStatus.message ?? 'Scanning SMS...',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF1D4ED8),
                                          ),
                                        ),
                                      ),
                                      if (syncStatus.total > 0)
                                        Text(
                                          '${((syncStatus.processed / syncStatus.total) * 100).toStringAsFixed(0)}%',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF2563EB)),
                                        ),
                                    ],
                                  ),
                                  if (syncStatus.total > 0) ...[
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: TweenAnimationBuilder<double>(
                                        duration: const Duration(milliseconds: 200),
                                        curve: Curves.easeOutCubic,
                                        tween: Tween<double>(
                                          end: (syncStatus.processed / syncStatus.total).clamp(0.0, 1.0),
                                        ),
                                        builder: (_, value, __) => LinearProgressIndicator(
                                          value: value,
                                          minHeight: 4,
                                          backgroundColor: const Color(0xFFDBEAFE),
                                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                    );
                  },
                ),

              // Compact Unreviewed Transactions Strip
              Builder(
                builder: (context) {
                  int unreviewedCount = 0;
                  var firstUnreviewed = transactions.isNotEmpty ? transactions.first : null;
                  for (final t in transactions) {
                    if (t.needsReview) {
                      if (unreviewedCount == 0) firstUnreviewed = t;
                      unreviewedCount++;
                    }
                  }
                  return AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: unreviewedCount == 0 || firstUnreviewed == null
                        ? const SizedBox.shrink()
                        : Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEFCE8),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFEF08A)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.help_outline_rounded, color: Color(0xFFCA8A04), size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '$unreviewedCount need${unreviewedCount == 1 ? 's' : ''} review',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF854D0E)),
                                  ),
                                ),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF854D0E),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () => ref.read(transactionsProvider.notifier).dismissAllReviews(),
                                  child: const Text('Dismiss', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                ),
                                const SizedBox(width: 4),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFCA8A04),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () {
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (_) => TransactionReviewSheet(transaction: firstUnreviewed!),
                                    );
                                  },
                                  child: const Text('Review', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                ),
                              ],
                            ),
                          ),
                  );
                },
              ),

              // Hero Spend & Budget Card
              Container(
                width: double.infinity,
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
                      color: const Color(0xFF0F172A).withValues(alpha: 0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _monthYearFmt.format(now).toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                        // Budget Target Edit Button
                        Material(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              final controller = TextEditingController(
                                text: ref.read(monthlyBudgetProvider).toStringAsFixed(0),
                              );
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  title: const Text('Set Monthly Budget Target', style: TextStyle(fontWeight: FontWeight.w700)),
                                  content: TextField(
                                    controller: controller,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Budget Limit (₹)',
                                      prefixText: '₹ ',
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF0F172A),
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      onPressed: () {
                                        final val = double.tryParse(controller.text.trim());
                                        if (val != null && val > 0) {
                                          ref.read(monthlyBudgetProvider.notifier).setBudget(val);
                                        }
                                        Navigator.pop(ctx);
                                      },
                                      child: const Text('Save'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.tune_rounded, size: 13, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text(
                                    'Set Budget',
                                    style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),
                    const Text(
                      'Total Spent',
                      style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      child: Text(
                        '₹${_currencyFmt.format(summary.totalDebit.round())}',
                        key: ValueKey(summary.totalDebit.round()),
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Animated Budget Progress Bar
                    Consumer(
                      builder: (context, ref, _) {
                        final budget = ref.watch(monthlyBudgetProvider);
                        final pct = (summary.totalDebit / budget).clamp(0.0, 1.0);
                        final pctText = (pct * 100).toStringAsFixed(0);
                        final isHigh = pct >= 0.85;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Budget: ₹${_currencyFmt.format(budget.round())} ($pctText% used)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isHigh ? const Color(0xFFFCA5A5) : const Color(0xFF94A3B8),
                                  ),
                                ),
                                Text(
                                  '$daysLeft days left',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                                tween: Tween<double>(end: pct),
                                builder: (_, animatedPct, __) => LinearProgressIndicator(
                                  value: animatedPct,
                                  minHeight: 6,
                                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isHigh ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 16),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 14),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('INCOME', style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8), letterSpacing: 0.8, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Text(
                                '₹${_currencyFmt.format(summary.totalCredit.round())}',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF34D399)),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 26, color: Colors.white12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('NET SAVED', style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8), letterSpacing: 0.8, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text(
                                  '${summary.netBalance >= 0 ? '+' : ''}₹${_currencyFmt.format(summary.netBalance.round())}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: summary.netBalance >= 0 ? Colors.white : const Color(0xFFFCA5A5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Bank Accounts Liquidity Carousel
              Consumer(
                builder: (context, ref, _) {
                  final snapshot = ref.watch(accountBalancesProvider);
                  if (snapshot.accountBalances.isEmpty) return const SizedBox.shrink();

                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.account_balance_rounded, size: 16, color: Color(0xFF0F172A)),
                                SizedBox(width: 6),
                                Text(
                                  'Liquid Bank Balances',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                ),
                              ],
                            ),
                            Text(
                              'Total: ₹${_currencyFmt.format(snapshot.totalLiquidity.round())}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF16A34A)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: snapshot.accountBalances.entries.map((e) {
                              return Container(
                                margin: const EdgeInsets.only(right: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE2E8F0),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(Icons.credit_card_rounded, size: 14, color: Color(0xFF475569)),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('A/C ••${e.key}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
                                        Text('₹${_currencyFmt.format(e.value.round())}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // Recent Transactions Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Transactions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    '${transactions.length} total logged',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
      if (recentTransactions.isEmpty)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPureManual ? Icons.edit_note_rounded : Icons.receipt_long_outlined,
                      size: 36,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isPureManual ? 'No Manual Entries Yet' : 'No Transactions Logged Yet',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isPureManual
                        ? 'You are in Pure Manual Mode.\nTap below to log a cash or card expense.'
                        : 'Tap below to scan SMS or add an entry manually',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    icon: Icon(isPureManual ? Icons.add_rounded : Icons.sync_rounded, size: 18),
                    label: Text(isPureManual ? 'Add First Manual Expense' : 'Scan Full SMS Inbox'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F172A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: () {
                      if (kIsWeb || isPureManual) {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const AddTransactionBottomSheet(),
                        );
                      } else {
                        askAndRequestSmsPermission(context, ref);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: recentTransactions.length,
            itemBuilder: (context, index) {
              final tx = recentTransactions[index];
              final cat = tx.categoryId != null
                  ? (categoryMap[tx.categoryId!] ??
                      const CategoryModel(name: 'Other', icon: '📦', color: '#64748B'))
                  : null;
              return TransactionItemTile(
                transaction: tx,
                resolvedCategory: cat,
                onDelete: () {
                  if (tx.id != null) {
                    ref.read(transactionsProvider.notifier).deleteTransaction(tx.id!);
                  }
                },
              );
            },
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.add_rounded, size: 22),
        label: const Text('Add Entry', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        onPressed: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const AddTransactionBottomSheet(),
          );
        },
      ),
    );
  }
}
