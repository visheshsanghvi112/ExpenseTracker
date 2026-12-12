// lib/features/transactions/transactions_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/providers/expense_providers.dart';
import '../../widgets/transaction_item_tile.dart';
import '../manual_entry/add_transaction_dialog.dart';

sealed class _TxListRow {}

class _DateHeaderRow extends _TxListRow {
  final DateTime date;
  final double dayDebit;
  _DateHeaderRow(this.date, this.dayDebit);
}

class _TxItemRow extends _TxListRow {
  final TransactionModel transaction;
  _TxItemRow(this.transaction);
}

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  static final DateFormat _keyDateFmt = DateFormat('yyyy-MM-dd');
  static final DateFormat _shortDateFmt = DateFormat('d MMM');
  static final DateFormat _fullDateFmt = DateFormat('EEEE, d MMMM yyyy');
  static final NumberFormat _currencyFmt = NumberFormat('#,##,###');

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final check = DateTime(date.year, date.month, date.day);

    if (check == today) {
      return 'Today, ${_shortDateFmt.format(date)}';
    } else if (check == yesterday) {
      return 'Yesterday, ${_shortDateFmt.format(date)}';
    } else {
      return _fullDateFmt.format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredTxs = ref.watch(filteredTransactionsProvider);
    final filter = ref.watch(transactionFilterProvider);
    final categories = ref.watch(categoriesProvider);
    final isPureManual = ref.watch(isPureManualModeProvider);

    final Map<int, CategoryModel> categoryMap = {
      for (final c in categories)
        if (c.id != null) c.id!: c,
    };

    // Flatten date headers and transaction items for O(viewport) lazy rendering
    final rows = <_TxListRow>[];
    String? currentDayKey;
    int headerIndex = -1;
    double currentDayDebit = 0.0;
    DateTime? currentDayDate;

    for (final tx in filteredTxs) {
      final key = _keyDateFmt.format(tx.date);
      if (key != currentDayKey) {
        if (headerIndex != -1 && currentDayDate != null) {
          rows[headerIndex] = _DateHeaderRow(currentDayDate, currentDayDebit);
        }
        currentDayKey = key;
        currentDayDate = tx.date;
        currentDayDebit = tx.isDebit ? tx.amount : 0.0;
        headerIndex = rows.length;
        rows.add(_DateHeaderRow(tx.date, currentDayDebit));
      } else if (tx.isDebit) {
        currentDayDebit += tx.amount;
      }
      rows.add(_TxItemRow(tx));
    }
    if (headerIndex != -1 && currentDayDate != null) {
      rows[headerIndex] = _DateHeaderRow(currentDayDate, currentDayDebit);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Transactions Log',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
            ),
            tooltip: 'Add Manual Transaction',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const AddTransactionBottomSheet(),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search & Filters Section
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                // Modern Search Bar
                TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    _searchDebounce?.cancel();
                    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
                      if (!mounted) return;
                      final latest = ref.read(transactionFilterProvider);
                      ref.read(transactionFilterProvider.notifier).state = latest.copyWith(
                        searchQuery: val,
                        clearSearch: val.isEmpty,
                      );
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search merchant, note, or amount...',
                    hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF64748B)),
                    suffixIcon: (filter.searchQuery?.isNotEmpty ?? false)
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF64748B)),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(transactionFilterProvider.notifier).state = filter.copyWith(clearSearch: true);
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: Color(0xFF0F172A), width: 1.5),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Filter Chips Scrollable Row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChip(
                        label: 'All (${filteredTxs.length})',
                        isSelected: filter.type == null && filter.categoryId == null,
                        onTap: () {
                          ref.read(transactionFilterProvider.notifier).state =
                              filter.copyWith(clearType: true, clearCategory: true);
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Expenses (Debit)',
                        isSelected: filter.type == TransactionType.debit,
                        onTap: () {
                          ref.read(transactionFilterProvider.notifier).state = filter.copyWith(
                            type: TransactionType.debit,
                            clearType: filter.type == TransactionType.debit,
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Income (Credit)',
                        isSelected: filter.type == TransactionType.credit,
                        onTap: () {
                          ref.read(transactionFilterProvider.notifier).state = filter.copyWith(
                            type: TransactionType.credit,
                            clearType: filter.type == TransactionType.credit,
                          );
                        },
                      ),
                      ...categories.map((cat) {
                        final isSelected = filter.categoryId == cat.id;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _FilterChip(
                            label: '${cat.icon} ${cat.name}',
                            isSelected: isSelected,
                            onTap: () {
                              ref.read(transactionFilterProvider.notifier).state = filter.copyWith(
                                categoryId: cat.id,
                                clearCategory: isSelected,
                              );
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // Count & Clear Filter Indicator
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${filteredTxs.length} transaction${filteredTxs.length == 1 ? '' : 's'} matching',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                ),
                if (filter.type != null || filter.categoryId != null || (filter.searchQuery != null && filter.searchQuery!.isNotEmpty))
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      ref.read(transactionFilterProvider.notifier).state = const TransactionFilter();
                    },
                    child: const Text(
                      'Clear Filters',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFEF4444)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Transactions List with lazy flattened date headers + items
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              child: filteredTxs.isEmpty
                  ? Center(
                      key: const ValueKey('empty'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFF1F5F9),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isPureManual ? Icons.edit_note_rounded : Icons.filter_alt_off_rounded,
                                size: 36,
                                color: const Color(0xFF94A3B8),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              isPureManual ? 'No Manual Transactions' : 'No Matching Transactions',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isPureManual
                                  ? 'You are in Pure Manual Mode.\nTap + to add a manual expense entry.'
                                  : 'Try changing your search query or active filter chips',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                            if (isPureManual) ...[
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Add Manual Transaction'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F172A),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                ),
                                onPressed: () {
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    builder: (_) => const AddTransactionBottomSheet(),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      key: const ValueKey('list'),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      itemCount: rows.length,
                      itemBuilder: (context, idx) {
                        final row = rows[idx];
                        if (row is _DateHeaderRow) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 8, left: 4, right: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDateHeader(row.date),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                if (row.dayDebit > 0)
                                  Text(
                                    'Day Total: ₹${_currencyFmt.format(row.dayDebit.round())}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }

                        final tx = (row as _TxItemRow).transaction;
                        final cat = tx.categoryId != null
                            ? (categoryMap[tx.categoryId!] ??
                                const CategoryModel(name: 'Other', icon: '📦', color: '#64748B'))
                            : null;

                        return Dismissible(
                          key: ValueKey(tx.id ?? '${tx.smsHash ?? 'm'}_${tx.createdAt.microsecondsSinceEpoch}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                          onDismissed: (_) {
                            if (tx.id != null) {
                              ref.read(transactionsProvider.notifier).deleteTransaction(tx.id!);
                            }
                          },
                          child: TransactionItemTile(
                            transaction: tx,
                            resolvedCategory: cat,
                            onDelete: () {
                              if (tx.id != null) {
                                ref.read(transactionsProvider.notifier).deleteTransaction(tx.id!);
                              }
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? const Color(0xFF0F172A) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
        ),
      ),
      child: InkWell(
        onTap: onTap,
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
