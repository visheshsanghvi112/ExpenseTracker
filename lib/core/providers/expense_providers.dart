// lib/core/providers/expense_providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../db/database_helper.dart';
import '../db/transaction_dao.dart';
import '../db/category_dao.dart';
import '../db/udhaari_dao.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import '../models/udhaari_model.dart';
import '../services/sms_parser_service.dart';
import '../services/sms_service.dart';
import '../../features/settings/ignored_senders_screen.dart';

// Singletons / Core Services
final dbHelperProvider = Provider((ref) => DatabaseHelper());
final transactionDaoProvider = Provider((ref) => TransactionDao(ref.watch(dbHelperProvider)));
final categoryDaoProvider = Provider((ref) => CategoryDao(ref.watch(dbHelperProvider)));
final udhaariDaoProvider = Provider((ref) => UdhaariDao(ref.watch(dbHelperProvider)));
final smsParserProvider = Provider((ref) => SmsParserService());
final smsServiceProvider = Provider((ref) => SmsService(ref.watch(smsParserProvider)));

// SMS Permission State Provider
final smsPermissionProvider = StateNotifierProvider<SmsPermissionNotifier, PermissionStatus>((ref) {
  return SmsPermissionNotifier(ref.watch(smsServiceProvider));
});

// Monthly Budget Target Provider
final monthlyBudgetProvider = StateProvider<double>((ref) => 30000.0);

// Total Scanned SMS Count Provider (Indicator for User)
final scannedSmsCountProvider = StateProvider<int>((ref) => 0);

class SmsPermissionNotifier extends StateNotifier<PermissionStatus> {
  final SmsService _smsService;

  SmsPermissionNotifier(this._smsService) : super(PermissionStatus.denied) {
    checkPermission();
  }

  Future<void> checkPermission() async {
    state = await _smsService.checkPermission();
  }

  Future<bool> requestPermission() async {
    final granted = await _smsService.requestPermission();
    state = await _smsService.checkPermission();
    return granted;
  }
}

// Categories State Provider
final categoriesProvider = StateNotifierProvider<CategoriesNotifier, List<CategoryModel>>((ref) {
  return CategoriesNotifier(ref.watch(categoryDaoProvider));
});

class CategoriesNotifier extends StateNotifier<List<CategoryModel>> {
  final CategoryDao _dao;

  CategoriesNotifier(this._dao) : super([]) {
    loadCategories();
  }

  Future<void> loadCategories() async {
    final cats = await _dao.getAll();
    if (cats.isEmpty) {
      state = defaultCategories;
    } else {
      state = cats;
    }
  }

  Future<void> addCategory(CategoryModel cat) async {
    await _dao.insert(cat);
    await loadCategories();
  }
}

// Syncing state
class SyncState {
  final bool isSyncing;
  final int processed;
  final int total;
  final String? message;

  const SyncState({
    this.isSyncing = false,
    this.processed = 0,
    this.total = 0,
    this.message,
  });

  SyncState copyWith({
    bool? isSyncing,
    int? processed,
    int? total,
    String? message,
  }) {
    return SyncState(
      isSyncing: isSyncing ?? this.isSyncing,
      processed: processed ?? this.processed,
      total: total ?? this.total,
      message: message ?? this.message,
    );
  }
}

final syncStatusProvider = StateProvider<SyncState>((ref) => const SyncState());

// Filter state
class TransactionFilter {
  final String? searchQuery;
  final String? type; // 'debit', 'credit', null for all
  final int? categoryId;
  final DateTime? fromDate;
  final DateTime? toDate;
  final bool? isReimbursable;
  final bool? isOwedByFriend;

  const TransactionFilter({
    this.searchQuery,
    this.type,
    this.categoryId,
    this.fromDate,
    this.toDate,
    this.isReimbursable,
    this.isOwedByFriend,
  });

  TransactionFilter copyWith({
    String? searchQuery,
    String? type,
    int? categoryId,
    DateTime? fromDate,
    DateTime? toDate,
    bool? isReimbursable,
    bool? isOwedByFriend,
    bool clearType = false,
    bool clearCategory = false,
    bool clearSearch = false,
    bool clearReimbursable = false,
    bool clearOwed = false,
  }) {
    return TransactionFilter(
      searchQuery: clearSearch ? null : (searchQuery ?? this.searchQuery),
      type: clearType ? null : (type ?? this.type),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
      isReimbursable: clearReimbursable ? null : (isReimbursable ?? this.isReimbursable),
      isOwedByFriend: clearOwed ? null : (isOwedByFriend ?? this.isOwedByFriend),
    );
  }
}

final transactionFilterProvider = StateProvider<TransactionFilter>((ref) => const TransactionFilter());

// Transactions List Provider
final transactionsProvider = StateNotifierProvider<TransactionsNotifier, List<TransactionModel>>((ref) {
  return TransactionsNotifier(
    ref.watch(transactionDaoProvider),
    ref.watch(smsServiceProvider),
    ref,
  );
});

class TransactionsNotifier extends StateNotifier<List<TransactionModel>> {
  final TransactionDao _dao;
  final SmsService _smsService;
  final Ref _ref;

  TransactionsNotifier(this._dao, this._smsService, this._ref) : super([]) {
    loadTransactions();
  }

  Future<void> loadTransactions() async {
    final list = await _dao.getAll();
    state = list;
  }

  Future<int> syncSms() async {
    _ref.read(syncStatusProvider.notifier).state = const SyncState(isSyncing: true, message: "Scanning SMS inbox...");
    try {
      final categories = _ref.read(categoriesProvider);
      final ignored = _ref.read(ignoredSendersListProvider);
      final parsedTxs = await _smsService.readAndParseAll(
        categories: categories.isEmpty ? defaultCategories : categories,
        ignoredSenders: ignored,
        onProgress: (processed, total) {
          _ref.read(scannedSmsCountProvider.notifier).state = total;
          _ref.read(syncStatusProvider.notifier).state = SyncState(
            isSyncing: true,
            processed: processed,
            total: total,
            message: "Scanned $processed / $total messages...",
          );
        },
      );

      final addedCount = await _dao.insertAll(parsedTxs);
      await loadTransactions();

      final totalScanned = _ref.read(scannedSmsCountProvider);
      _ref.read(syncStatusProvider.notifier).state = SyncState(
        isSyncing: false,
        processed: totalScanned,
        total: totalScanned,
        message: addedCount > 0 ? "Scanned $totalScanned messages • Added $addedCount transactions" : "Scanned $totalScanned messages • Up to date",
      );
      return addedCount;
    } catch (e) {
      _ref.read(syncStatusProvider.notifier).state = SyncState(
        isSyncing: false,
        message: "SMS Sync failed: ${e.toString()}",
      );
      return 0;
    }
  }

  Future<void> addManualTransaction({
    required double amount,
    required String type,
    int? categoryId,
    String? merchant,
    String? note,
    required DateTime date,
    bool isReimbursable = false,
    bool isOwedByFriend = false,
  }) async {
    final tx = TransactionModel(
      amount: amount,
      type: type,
      categoryId: categoryId,
      merchant: merchant,
      note: note,
      source: TransactionSource.manual,
      date: date,
      createdAt: DateTime.now(),
      isReimbursable: isReimbursable,
      isOwedByFriend: isOwedByFriend,
    );

    await _dao.insert(tx);
    await loadTransactions();
  }

  Future<void> updateTransaction(TransactionModel tx) async {
    await _dao.update(tx);
    await loadTransactions();
  }

  Future<void> deleteTransaction(int id) async {
    await _dao.delete(id);
    await loadTransactions();
  }

  Future<void> clearAll() async {
    await _dao.deleteAll();
    state = [];
  }
}

// Filtered Transactions Derived Provider
final filteredTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  final txs = ref.watch(transactionsProvider);
  final filter = ref.watch(transactionFilterProvider);

  return txs.where((tx) {
    if (filter.type != null && tx.type != filter.type) return false;
    if (filter.categoryId != null && tx.categoryId != filter.categoryId) return false;
    if (filter.fromDate != null && tx.date.isBefore(filter.fromDate!)) return false;
    if (filter.toDate != null && tx.date.isAfter(filter.toDate!)) return false;
    if (filter.isReimbursable != null && tx.isReimbursable != filter.isReimbursable) return false;
    if (filter.isOwedByFriend != null && tx.isOwedByFriend != filter.isOwedByFriend) return false;

    if (filter.searchQuery != null && filter.searchQuery!.isNotEmpty) {
      final query = filter.searchQuery!.toLowerCase();
      final merchant = (tx.merchant ?? '').toLowerCase();
      final note = (tx.note ?? '').toLowerCase();
      final amount = tx.amount.toString();
      if (!merchant.contains(query) && !note.contains(query) && !amount.contains(query)) {
        return false;
      }
    }
    return true;
  }).toList();
});

// Summary Analytics Provider
class ExpenseSummary {
  final double totalDebit;
  final double totalCredit;
  final double netBalance;
  final Map<int, double> categorySpend;

  const ExpenseSummary({
    this.totalDebit = 0.0,
    this.totalCredit = 0.0,
    this.netBalance = 0.0,
    this.categorySpend = const {},
  });
}

final monthlySummaryProvider = Provider<ExpenseSummary>((ref) {
  final txs = ref.watch(transactionsProvider);
  final now = DateTime.now();

  double debit = 0.0;
  double credit = 0.0;
  final Map<int, double> catSpend = {};

  for (final tx in txs) {
    if (tx.date.year == now.year && tx.date.month == now.month) {
      if (tx.isDebit) {
        debit += tx.amount;
        if (tx.categoryId != null) {
          catSpend[tx.categoryId!] = (catSpend[tx.categoryId!] ?? 0.0) + tx.amount;
        } else {
          catSpend[-1] = (catSpend[-1] ?? 0.0) + tx.amount;
        }
      } else {
        credit += tx.amount;
      }
    }
  }

  return ExpenseSummary(
    totalDebit: debit,
    totalCredit: credit,
    netBalance: credit - debit,
    categorySpend: catSpend,
  );
});

// Account Balances Liquidity Provider
class AccountBalanceSnapshot {
  final Map<String, double> accountBalances; // '4321': 48200.0
  final double totalLiquidity;

  const AccountBalanceSnapshot({
    required this.accountBalances,
    required this.totalLiquidity,
  });
}

final accountBalancesProvider = Provider<AccountBalanceSnapshot>((ref) {
  final txs = ref.watch(transactionsProvider);
  final smsService = ref.watch(smsServiceProvider);

  final Map<String, double> balances = {...smsService.lastExtractedBalances};
  final Map<String, DateTime> balanceDates = {};

  final sorted = [...txs]..sort((a, b) => a.date.compareTo(b.date));
  for (final tx in sorted) {
    if (tx.accountLast4 != null && tx.availableBalance != null && tx.availableBalance! > 0) {
      final acc = tx.accountLast4!;
      if (!balances.containsKey(acc) || !balanceDates.containsKey(acc) || tx.date.isAfter(balanceDates[acc]!)) {
        balanceDates[acc] = tx.date;
        balances[acc] = tx.availableBalance!;
      }
    }
  }

  double total = 0.0;
  for (final b in balances.values) {
    total += b;
  }

  return AccountBalanceSnapshot(
    accountBalances: balances,
    totalLiquidity: total,
  );
});

// Udhaari (Lent/Borrowed Money) Provider
final udhaariProvider = StateNotifierProvider<UdhaariNotifier, List<UdhaariModel>>((ref) {
  return UdhaariNotifier(ref.watch(udhaariDaoProvider));
});

class UdhaariNotifier extends StateNotifier<List<UdhaariModel>> {
  final UdhaariDao _dao;

  UdhaariNotifier(this._dao) : super([]) {
    loadUdhaari();
  }

  Future<void> loadUdhaari() async {
    state = await _dao.getAll();
  }

  Future<void> addUdhaari({
    required String personName,
    required double amount,
    required String type, // 'given' | 'taken'
    required DateTime date,
    String? note,
  }) async {
    final item = UdhaariModel(
      personName: personName,
      amount: amount,
      type: type,
      date: date,
      note: note,
      createdAt: DateTime.now(),
    );

    await _dao.insert(item);
    await loadUdhaari();
  }

  Future<void> toggleSettled(UdhaariModel item) async {
    await _dao.toggleSettled(item);
    await loadUdhaari();
  }

  Future<void> deleteUdhaari(int id) async {
    await _dao.delete(id);
    await loadUdhaari();
  }
}

// Upcoming Credit Card & SIP Bill Alerts Provider
final billAlertsProvider = FutureProvider<List<SmsBillAlert>>((ref) async {
  final smsService = ref.watch(smsServiceProvider);
  return await smsService.fetchBillAlerts();
});
