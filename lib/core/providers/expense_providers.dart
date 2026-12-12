// lib/core/providers/expense_providers.dart

import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../db/database_helper.dart';
import '../db/transaction_dao.dart';
import '../db/category_dao.dart';
import '../db/contact_dao.dart';
import '../db/udhaari_dao.dart';
import '../db/merchant_rule_dao.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import '../models/contact_model.dart';
import '../models/udhaari_model.dart';
import '../models/merchant_rule_model.dart';
import '../services/sms_parser_service.dart';
import '../services/sms_service.dart';

// Singletons / Core Services
final dbHelperProvider = Provider((ref) => DatabaseHelper());
final transactionDaoProvider = Provider((ref) => TransactionDao(ref.watch(dbHelperProvider)));
final categoryDaoProvider = Provider((ref) => CategoryDao(ref.watch(dbHelperProvider)));
final contactDaoProvider = Provider((ref) => ContactDao(ref.watch(dbHelperProvider)));
final udhaariDaoProvider = Provider((ref) => UdhaariDao(ref.watch(dbHelperProvider)));
final merchantRuleDaoProvider = Provider((ref) => MerchantRuleDao(ref.watch(dbHelperProvider)));
final smsParserProvider = Provider((ref) => SmsParserService());
final smsServiceProvider = Provider((ref) => SmsService());

/// Coordinates SQLite initialization and settings/rules hydration before SMS sync runs.
final appBootstrapProvider = FutureProvider<void>((ref) async {
  await ref.read(dbHelperProvider).database;
  await Future.wait([
    ref.read(monthlyBudgetProvider.notifier).ensureLoaded(),
    ref.read(isPureManualModeProvider.notifier).ensureLoaded(),
    ref.read(persistedBalancesProvider.notifier).ensureLoaded(),
    ref.read(accountInstrumentTypeProvider.notifier).ensureLoaded(),
    ref.read(ignoredSmsProvider.notifier).ensureLoaded(),
    ref.read(categoriesProvider.notifier).ensureLoaded(),
    ref.read(merchantRulesProvider.notifier).ensureLoaded(),
    ref.read(contactsProvider.notifier).ensureLoaded(),
    ref.read(udhaariProvider.notifier).ensureLoaded(),
    ref.read(transactionsProvider.notifier).ensureLoaded(),
  ]);
});

// Merchant Rules Provider
final merchantRulesProvider = StateNotifierProvider<MerchantRulesNotifier, List<MerchantRuleModel>>((ref) {
  return MerchantRulesNotifier(ref.watch(merchantRuleDaoProvider));
});

class MerchantRulesNotifier extends StateNotifier<List<MerchantRuleModel>> {
  final MerchantRuleDao _dao;
  late final Future<void> _initialLoad;
  MerchantRulesNotifier(this._dao) : super([]) {
    _initialLoad = loadRules();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> loadRules() async {
    try {
      final rules = await _dao.getAll();
      if (mounted) state = rules;
    } catch (_) {}
  }

  Future<void> addOrUpdateRule(MerchantRuleModel rule) async {
    await _dao.insertOrUpdate(rule);
    await loadRules();
  }

  Future<void> deleteRule(int id) async {
    await _dao.delete(id);
    await loadRules();
  }
}

// Contacts Provider (for Khatabook & Pinned Brothers)
final contactsProvider = StateNotifierProvider<ContactsNotifier, List<ContactModel>>((ref) {
  return ContactsNotifier(ref.watch(contactDaoProvider));
});

class ContactsNotifier extends StateNotifier<List<ContactModel>> {
  final ContactDao _dao;
  late final Future<void> _initialLoad;
  ContactsNotifier(this._dao) : super([]) {
    _initialLoad = loadContacts();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> loadContacts() async {
    try {
      final list = await _dao.getAll();
      if (mounted) state = list;
    } catch (_) {}
  }

  Future<int> getOrCreateContact(String name, {String? phone}) async {
    final id = await _dao.getOrCreateByName(name, phone: phone);
    await loadContacts();
    return id;
  }

  Future<void> togglePin(ContactModel contact) async {
    if (contact.id == null) return;
    await _dao.togglePin(contact.id!, !contact.isPinned);
    await loadContacts();
  }

  Future<void> setPinnedByName(String name, bool pinned, {String? phone}) async {
    final id = await _dao.getOrCreateByName(name, phone: phone);
    await _dao.togglePin(id, pinned);
    await loadContacts();
  }
}

// SMS Permission State Provider
final smsPermissionProvider = StateNotifierProvider<SmsPermissionNotifier, PermissionStatus>((ref) {
  return SmsPermissionNotifier(ref.watch(smsServiceProvider));
});

// Monthly Budget Target Provider (persisted in SQLite app_settings)
final monthlyBudgetProvider = StateNotifierProvider<MonthlyBudgetNotifier, double>((ref) {
  return MonthlyBudgetNotifier(ref.watch(dbHelperProvider));
});

class MonthlyBudgetNotifier extends StateNotifier<double> {
  final DatabaseHelper _db;
  static const _key = 'monthly_budget';
  late final Future<void> _initialLoad;

  MonthlyBudgetNotifier(this._db) : super(30000.0) {
    _initialLoad = _load();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> _load() async {
    try {
      final raw = await _db.getSetting(_key);
      final parsed = raw != null ? double.tryParse(raw) : null;
      if (mounted && parsed != null && parsed > 0) {
        state = parsed;
      }
    } catch (_) {}
  }

  Future<void> setBudget(double value) async {
    if (value <= 0) return;
    state = value;
    try {
      await _db.setSetting(_key, value.toString());
    } catch (_) {}
  }
}

// Total Scanned SMS Count Provider (Indicator for User)
final scannedSmsCountProvider = StateProvider<int>((ref) => 0);

/// Tracking Start Date: optional cutoff date for SMS import/filter.
/// Null (default) scans and displays ALL SMS messages in the inbox.
final trackingStartDateProvider = StateProvider<DateTime?>((ref) => null);

/// Pure Manual Mode: defaults to true on Web where SMS is unavailable.
final isPureManualModeProvider = StateNotifierProvider<ManualModeNotifier, bool>((ref) {
  return ManualModeNotifier(ref.watch(dbHelperProvider));
});

class ManualModeNotifier extends StateNotifier<bool> {
  final DatabaseHelper _db;
  static const _key = 'pure_manual_mode';
  late final Future<void> _initialLoad;

  ManualModeNotifier(this._db) : super(kIsWeb) {
    _initialLoad = kIsWeb ? Future.value() : _load();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> _load() async {
    try {
      final raw = await _db.getSetting(_key);
      if (mounted && raw != null) {
        state = raw == 'true';
      }
    } catch (_) {}
  }

  Future<void> setManualMode(bool enabled) async {
    if (kIsWeb) return;
    state = enabled;
    try {
      await _db.setSetting(_key, enabled.toString());
    } catch (_) {}
  }
}

/// Persisted SMS Account Balances snapshot (survives restarts & incremental syncs)
final persistedBalancesProvider = StateNotifierProvider<PersistedBalancesNotifier, Map<String, double>>((ref) {
  return PersistedBalancesNotifier(
    ref.watch(dbHelperProvider),
    ref.watch(smsServiceProvider),
  );
});

class PersistedBalancesNotifier extends StateNotifier<Map<String, double>> {
  final DatabaseHelper _db;
  final SmsService _smsService;
  static const _key = 'sms_account_balances';
  late final Future<void> _initialLoad;

  PersistedBalancesNotifier(this._db, this._smsService) : super({}) {
    _initialLoad = _load();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> _load() async {
    try {
      final raw = await _db.getSetting(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final restored = <String, double>{
        for (final entry in decoded.entries)
          if (entry.value is num) entry.key: (entry.value as num).toDouble(),
      };
      if (restored.isNotEmpty) {
        _smsService.lastExtractedBalances = {
          ...restored,
          ..._smsService.lastExtractedBalances,
        };
        if (mounted) state = _smsService.lastExtractedBalances;
      }
    } catch (_) {}
  }

  Future<void> saveBalances(Map<String, double> balances) async {
    final merged = {...state, ...balances};
    state = merged;
    _smsService.lastExtractedBalances = merged;
    try {
      await _db.setSetting(_key, jsonEncode(merged));
    } catch (_) {}
  }
}

/// Persisted Instrument type map: account last4 -> 'card' | 'bank' | 'wallet'
final accountInstrumentTypeProvider = StateNotifierProvider<AccountInstrumentTypeNotifier, Map<String, String>>((ref) {
  return AccountInstrumentTypeNotifier(ref.watch(dbHelperProvider));
});

class AccountInstrumentTypeNotifier extends StateNotifier<Map<String, String>> {
  final DatabaseHelper _db;
  static const _key = 'account_instrument_types';
  late final Future<void> _initialLoad;

  AccountInstrumentTypeNotifier(this._db) : super({}) {
    _initialLoad = _load();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> _load() async {
    try {
      final raw = await _db.getSetting(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final restored = <String, String>{
        for (final entry in decoded.entries)
          if (entry.value is String) entry.key: entry.value as String,
      };
      if (mounted && restored.isNotEmpty) {
        state = restored;
      }
    } catch (_) {}
  }

  Future<void> mergeAndSave(Map<String, String> updates) async {
    if (updates.isEmpty) return;
    final merged = {...state, ...updates};
    state = merged;
    try {
      await _db.setSetting(_key, jsonEncode(merged));
    } catch (_) {}
  }
}

class IgnoredSmsRulesState {
  final Set<String> hashes;
  final Set<String> senders;
  final Set<String> patterns;

  const IgnoredSmsRulesState({
    this.hashes = const {},
    this.senders = const {},
    this.patterns = const {},
  });

  int get totalRuleCount => hashes.length + senders.length + patterns.length;
}

/// Persisted on-device spam & ignored SMS rules (survives restarts and full rescans).
final ignoredSmsProvider = StateNotifierProvider<IgnoredSmsNotifier, IgnoredSmsRulesState>((ref) {
  return IgnoredSmsNotifier(ref.watch(dbHelperProvider));
});

class IgnoredSmsNotifier extends StateNotifier<IgnoredSmsRulesState> {
  final DatabaseHelper _db;
  static const _key = 'ignored_sms_rules';
  late final Future<void> _initialLoad;

  IgnoredSmsNotifier(this._db) : super(const IgnoredSmsRulesState()) {
    _initialLoad = _load();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> _load() async {
    try {
      final raw = await _db.getSetting(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final hashes = ((decoded['hashes'] as List<dynamic>?) ?? const [])
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .toSet();
      final senders = ((decoded['senders'] as List<dynamic>?) ?? const [])
          .whereType<String>()
          .map((s) => s.trim().toLowerCase())
          .where((s) => s.isNotEmpty)
          .toSet();
      final patterns = ((decoded['patterns'] as List<dynamic>?) ?? const [])
          .whereType<String>()
          .map((s) => s.trim().toLowerCase())
          .where((s) => s.isNotEmpty)
          .toSet();
      if (mounted) {
        state = IgnoredSmsRulesState(
          hashes: hashes,
          senders: senders,
          patterns: patterns,
        );
      }
    } catch (_) {}
  }

  Future<void> _save(IgnoredSmsRulesState next) async {
    state = next;
    try {
      await _db.setSetting(
        _key,
        jsonEncode({
          'hashes': next.hashes.toList(),
          'senders': next.senders.toList(),
          'patterns': next.patterns.toList(),
        }),
      );
    } catch (_) {}
  }

  /// Adds an ignored SMS hash and optionally a safe recurring spam signature/sender.
  Future<String?> addIgnoredTransaction({
    String? smsHash,
    String? rawSms,
    String? sender,
    bool blockSimilar = false,
    String? customPattern,
  }) async {
    await ensureLoaded();
    final nextHashes = {...state.hashes};
    if (smsHash != null && smsHash.trim().isNotEmpty) {
      nextHashes.add(smsHash.trim());
    }

    final nextSenders = {...state.senders};
    if (blockSimilar && sender != null && sender.trim().isNotEmpty) {
      final fam = SmsService.extractSenderFamily(sender);
      if (fam.isNotEmpty) nextSenders.add(fam);
    }

    final nextPatterns = {...state.patterns};
    String? addedPattern;
    if (blockSimilar) {
      final candidate = (customPattern != null && customPattern.trim().isNotEmpty)
          ? customPattern.trim().toLowerCase()
          : SmsService.extractSpamPatternFromRawSms(rawSms);
      if (candidate != null && candidate.length >= 4) {
        nextPatterns.add(candidate);
        addedPattern = candidate;
      }
    }

    await _save(IgnoredSmsRulesState(
      hashes: nextHashes,
      senders: nextSenders,
      patterns: nextPatterns,
    ));
    return addedPattern;
  }

  Future<void> clearAll() async {
    await _save(const IgnoredSmsRulesState());
  }
}

class SmsPermissionNotifier extends StateNotifier<PermissionStatus> {
  final SmsService _smsService;

  SmsPermissionNotifier(this._smsService) : super(PermissionStatus.denied) {
    checkPermission();
  }

  Future<PermissionStatus> checkPermission() async {
    final next = await _smsService.checkPermission();
    if (mounted) state = next;
    return next;
  }

  Future<PermissionStatus> requestPermissionStatus() async {
    final next = await _smsService.requestPermissionStatus();
    if (mounted) state = next;
    return next;
  }

  Future<bool> requestPermission() async {
    final status = await requestPermissionStatus();
    return status.isGranted;
  }
}

// Categories State Provider
final categoriesProvider = StateNotifierProvider<CategoriesNotifier, List<CategoryModel>>((ref) {
  return CategoriesNotifier(ref.watch(categoryDaoProvider));
});

class CategoriesNotifier extends StateNotifier<List<CategoryModel>> {
  final CategoryDao _dao;
  late final Future<void> _initialLoad;

  CategoriesNotifier(this._dao) : super([]) {
    _initialLoad = loadCategories();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> loadCategories() async {
    try {
      final cats = await _dao.getAll();
      if (!mounted) return;
      state = cats.isEmpty ? defaultCategories : cats;
    } catch (_) {}
  }

  Future<void> addCategory(CategoryModel cat) async {
    await saveCategory(cat);
  }

  Future<void> saveCategory(CategoryModel cat) async {
    if (cat.id != null) {
      await _dao.update(cat);
    } else {
      await _dao.insert(cat);
    }
    await loadCategories();
  }

  Future<void> deleteCategory(int id) async {
    await _dao.delete(id);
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

  const TransactionFilter({
    this.searchQuery,
    this.type,
    this.categoryId,
    this.fromDate,
    this.toDate,
  });

  TransactionFilter copyWith({
    String? searchQuery,
    String? type,
    int? categoryId,
    DateTime? fromDate,
    DateTime? toDate,
    bool clearType = false,
    bool clearCategory = false,
    bool clearSearch = false,
  }) {
    return TransactionFilter(
      searchQuery: clearSearch ? null : (searchQuery ?? this.searchQuery),
      type: clearType ? null : (type ?? this.type),
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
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
  late final Future<void> _initialLoad;

  TransactionsNotifier(this._dao, this._smsService, this._ref) : super([]) {
    _initialLoad = loadTransactions();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> loadTransactions() async {
    try {
      final list = await _dao.getAll(includeRawSms: false);
      if (mounted) state = list;
    } catch (_) {}
  }

  Future<int> syncSms({bool fullRescan = false}) async {
    if (_ref.read(syncStatusProvider).isSyncing) {
      return 0;
    }
    await _ref.read(appBootstrapProvider.future);
    if (_ref.read(isPureManualModeProvider) || !_smsService.isSmsSupportedPlatform) {
      return 0;
    }

    final permStatus = await _ref.read(smsPermissionProvider.notifier).checkPermission();
    if (!permStatus.isGranted) {
      _ref.read(syncStatusProvider.notifier).state = const SyncState(
        isSyncing: false,
        message: "Grant SMS permission to scan your inbox.",
      );
      return 0;
    }

    _ref.read(syncStatusProvider.notifier).state = const SyncState(isSyncing: true, message: "Scanning SMS inbox...");
    try {
      final db = _ref.read(dbHelperProvider);
      final categories = _ref.read(categoriesProvider);
      final trackingStartDate = _ref.read(trackingStartDateProvider);
      final userRules = _ref.read(merchantRulesProvider);
      final ignoredRules = _ref.read(ignoredSmsProvider);

      int? incrementalSinceTs;
      if (!fullRescan && trackingStartDate == null) {
        final rawLastTs = await db.getSetting('last_sms_sync_ts');
        final parsedTs = rawLastTs != null ? int.tryParse(rawLastTs) : null;
        if (parsedTs != null && parsedTs > 0) {
          incrementalSinceTs = (parsedTs - 120000).clamp(0, parsedTs);
        }
      }

      final parsedTxs = await _smsService.readAndParseAll(
        categories: categories.isEmpty ? defaultCategories : categories,
        userRules: userRules,
        ignoredSenders: ignoredRules.senders,
        ignoredHashes: ignoredRules.hashes,
        ignoredPatterns: ignoredRules.patterns,
        sinceDate: trackingStartDate,
        sinceTimestamp: incrementalSinceTs,
        onProgress: (processed, total) {
          _ref.read(scannedSmsCountProvider.notifier).state = total;
          _ref.read(syncStatusProvider.notifier).state = SyncState(
            isSyncing: true,
            processed: processed,
            total: total,
            message: total > 0 && processed == 0
                ? "Reading $total SMS messages..."
                : "Scanned $processed / $total messages...",
          );
        },
      );

      // Persist instrument types and extracted bank balances in app_settings
      await _detectAndPersistInstrumentTypes(parsedTxs);
      if (_smsService.lastExtractedBalances.isNotEmpty) {
        await _ref.read(persistedBalancesProvider.notifier).saveBalances(_smsService.lastExtractedBalances);
      }

      int addedCount = 0;
      int updatedCount = 0;
      int prunedCount = 0;
      if (fullRescan) {
        final rescan = await _dao.reconcileFullSmsRescan(
          parsedTxs,
          sinceDate: trackingStartDate,
        );
        addedCount = rescan.added;
        updatedCount = rescan.updated;
        prunedCount = rescan.pruned;
      } else {
        addedCount = await _dao.insertAll(parsedTxs);
      }

      final maxTs = _smsService.lastScannedMaxTimestampMs;
      if (maxTs != null && maxTs > 0) {
        await db.setSetting('last_sms_sync_ts', maxTs.toString());
      }
      await loadTransactions();

      final totalScanned = _ref.read(scannedSmsCountProvider);
      final statusMsg = fullRescan
          ? "Rescanned $totalScanned SMS • +$addedCount added, $updatedCount updated, $prunedCount spam removed"
          : (addedCount > 0
              ? "Scanned $totalScanned messages • Added $addedCount transactions"
              : "Scanned $totalScanned messages • Up to date");
      _ref.read(syncStatusProvider.notifier).state = SyncState(
        isSyncing: false,
        processed: totalScanned,
        total: totalScanned,
        message: statusMsg,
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

  Future<void> _detectAndPersistInstrumentTypes(List<TransactionModel> txs) async {
    final existing = _ref.read(accountInstrumentTypeProvider);
    final updates = <String, String>{};
    for (final tx in txs) {
      final acc = tx.accountLast4;
      if (acc == null || existing.containsKey(acc) || updates.containsKey(acc)) continue;
      final rawSms = (tx.rawSms ?? '').toLowerCase();
      if (rawSms.contains('credit card') || rawSms.contains('cc stmt') || rawSms.contains('card ending') || rawSms.contains('card xx')) {
        updates[acc] = 'card';
      } else if (rawSms.contains('wallet') || rawSms.contains('paytm bank') || rawSms.contains('phonepe wallet')) {
        updates[acc] = 'wallet';
      } else {
        updates[acc] = 'bank';
      }
    }
    if (updates.isNotEmpty) {
      await _ref.read(accountInstrumentTypeProvider.notifier).mergeAndSave(updates);
    }
  }

  Future<void> saveSplit({
    required TransactionModel transaction,
    required int? mySharePaise,
    required List<SplitAllocationInput> splits,
    String? splitNote,
  }) async {
    await _dao.saveSplit(
      transaction: transaction,
      mySharePaise: mySharePaise,
      splits: splits,
      splitNote: splitNote,
    );
    await Future.wait([
      loadTransactions(),
      _ref.read(udhaariProvider.notifier).loadUdhaari(),
      _ref.read(contactsProvider.notifier).loadContacts(),
    ]);
  }

  Future<void> clearSplit(int txId) async {
    await _dao.clearSplit(txId);
    await Future.wait([
      loadTransactions(),
      _ref.read(udhaariProvider.notifier).loadUdhaari(),
    ]);
  }

  Future<void> updateTransactionWithRule({
    required int id,
    required String newMerchant,
    int? newCategoryId,
    bool saveAsRule = false,
    String? rulePattern,
  }) async {
    final current = state.firstWhere((t) => t.id == id);
    final updated = current.copyWith(
      merchant: newMerchant,
      categoryId: newCategoryId,
      needsReview: false,
      isUserLocked: true,
    );
    await _dao.update(updated);

    if (saveAsRule && rulePattern != null && rulePattern.trim().isNotEmpty) {
      final ruleDao = _ref.read(merchantRuleDaoProvider);
      await ruleDao.insertOrUpdate(MerchantRuleModel(
        pattern: rulePattern.trim(),
        merchantName: newMerchant.trim(),
        categoryId: newCategoryId,
      ));
      await _ref.read(merchantRulesProvider.notifier).loadRules();

      final cleanPat = rulePattern.trim().toLowerCase();
      final cascadeUpdates = <TransactionModel>[];
      for (final tx in state) {
        if (tx.id == id) continue;
        final raw = (tx.rawSms ?? '').toLowerCase();
        final m = (tx.merchant ?? '').toLowerCase();
        if (raw.contains(cleanPat) || m.contains(cleanPat)) {
          cascadeUpdates.add(tx.copyWith(
            merchant: newMerchant,
            categoryId: newCategoryId ?? tx.categoryId,
            needsReview: false,
          ));
        }
      }
      await _dao.updateMany(cascadeUpdates);
    }

    await loadTransactions();
  }

  Future<void> addManualTransaction({
    required double amount,
    required String type,
    int? categoryId,
    String? merchant,
    String? note,
    required DateTime date,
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
    );

    await _dao.insert(tx);
    await loadTransactions();
  }

  Future<void> updateTransaction(TransactionModel tx) async {
    await _dao.update(tx.copyWith(isUserLocked: true));
    await loadTransactions();
  }

  Future<void> dismissReview(TransactionModel tx) async {
    final updated = tx.copyWith(needsReview: false);
    await _dao.update(updated);
    await loadTransactions();
  }

  Future<void> dismissAllReviews() async {
    final pending = state.where((t) => t.needsReview).map((t) => t.copyWith(needsReview: false)).toList();
    await _dao.updateMany(pending);
    await loadTransactions();
  }

  Future<void> deleteTransaction(int id) async {
    await _dao.delete(id);
    await loadTransactions();
  }

  /// Deletes a false-positive transaction and records its hash (and optional recurring
  /// spam pattern) so neither incremental syncs nor full rescans ever re-import it.
  Future<String?> markTransactionAsSpam(
    TransactionModel tx, {
    bool blockSimilar = false,
    String? customPattern,
  }) async {
    String? rawSms = tx.rawSms;
    if ((rawSms == null || rawSms.isEmpty) && tx.id != null) {
      rawSms = await _dao.getRawSmsById(tx.id!);
    }
    final addedPattern = await _ref.read(ignoredSmsProvider.notifier).addIgnoredTransaction(
          smsHash: tx.smsHash,
          rawSms: rawSms,
          blockSimilar: blockSimilar,
          customPattern: customPattern,
        );
    if (tx.id != null) {
      await _dao.delete(tx.id!);
    }
    if (blockSimilar && addedPattern != null) {
      await _dao.deleteUnlockedSmsMatchingPattern(addedPattern);
    }
    await Future.wait([
      loadTransactions(),
      _ref.read(udhaariProvider.notifier).loadUdhaari(),
    ]);
    return addedPattern;
  }

  Future<void> clearAll() async {
    await _dao.deleteAll();
    state = [];
  }
}

/// Visible Transactions Derived Provider
final visibleTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  final allTxs = ref.watch(transactionsProvider);
  final isPureManual = ref.watch(isPureManualModeProvider);

  if (isPureManual) {
    return allTxs
        .where((tx) => tx.source == TransactionSource.manual || tx.source.toLowerCase() == 'manual')
        .toList();
  }
  return allTxs;
});

// Filtered Transactions Derived Provider
final filteredTransactionsProvider = Provider<List<TransactionModel>>((ref) {
  final txs = ref.watch(visibleTransactionsProvider);
  final filter = ref.watch(transactionFilterProvider);
  final trackingStart = ref.watch(trackingStartDateProvider);
  final isPureManual = ref.watch(isPureManualModeProvider);

  return txs.where((tx) {
    if (!isPureManual && trackingStart != null && tx.date.isBefore(trackingStart)) return false;

    if (filter.type != null && tx.type != filter.type) return false;
    if (filter.categoryId != null && tx.categoryId != filter.categoryId) return false;
    if (filter.fromDate != null && tx.date.isBefore(filter.fromDate!)) return false;
    if (filter.toDate != null && tx.date.isAfter(filter.toDate!)) return false;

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

// Summary Analytics Provider (uses effectiveAmount so split expenses count only your personal share)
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
  final txs = ref.watch(visibleTransactionsProvider);
  final now = DateTime.now();

  double debit = 0.0;
  double credit = 0.0;
  final Map<int, double> catSpend = {};

  for (final tx in txs) {
    if (tx.date.year == now.year && tx.date.month == now.month) {
      if (tx.isDebit) {
        final personalSpend = tx.effectiveAmount;
        debit += personalSpend;
        if (tx.categoryId != null) {
          catSpend[tx.categoryId!] = (catSpend[tx.categoryId!] ?? 0.0) + personalSpend;
        } else {
          catSpend[-1] = (catSpend[-1] ?? 0.0) + personalSpend;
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

// Account Balances Liquidity Provider with Instrument Type (hydrated from app_settings + tx snapshots)
class AccountBalanceSnapshot {
  final Map<String, double> accountBalances;
  final Map<String, String> instrumentTypes;
  final double totalLiquidity;
  final double totalBankLiquidity;

  const AccountBalanceSnapshot({
    required this.accountBalances,
    this.instrumentTypes = const {},
    required this.totalLiquidity,
    this.totalBankLiquidity = 0.0,
  });
}

final accountBalancesProvider = Provider<AccountBalanceSnapshot>((ref) {
  final isPureManual = ref.watch(isPureManualModeProvider);
  if (isPureManual) {
    return const AccountBalanceSnapshot(
      accountBalances: {},
      instrumentTypes: {},
      totalLiquidity: 0.0,
      totalBankLiquidity: 0.0,
    );
  }

  final txs = ref.watch(visibleTransactionsProvider);
  final persistedBalances = ref.watch(persistedBalancesProvider);
  final instrumentTypes = ref.watch(accountInstrumentTypeProvider);

  final Map<String, double> balances = {...persistedBalances};
  final Map<String, DateTime> balanceDates = {};

  for (final tx in txs) {
    if (tx.accountLast4 != null && tx.availableBalance != null && tx.availableBalance! > 0) {
      final acc = tx.accountLast4!;
      if (persistedBalances.containsKey(acc)) continue;
      if (!balances.containsKey(acc) || !balanceDates.containsKey(acc) || tx.date.isAfter(balanceDates[acc]!)) {
        balanceDates[acc] = tx.date;
        balances[acc] = tx.availableBalance!;
      }
    }
  }

  double total = 0.0;
  double bankTotal = 0.0;
  for (final entry in balances.entries) {
    total += entry.value;
    final itype = instrumentTypes[entry.key] ?? 'bank';
    if (itype != 'card') bankTotal += entry.value;
  }

  return AccountBalanceSnapshot(
    accountBalances: balances,
    instrumentTypes: instrumentTypes,
    totalLiquidity: total,
    totalBankLiquidity: bankTotal,
  );
});

// Udhaari (Khatabook Lent/Borrowed) Provider
final udhaariProvider = StateNotifierProvider<UdhaariNotifier, List<UdhaariModel>>((ref) {
  return UdhaariNotifier(ref.watch(udhaariDaoProvider), ref);
});

class UdhaariNotifier extends StateNotifier<List<UdhaariModel>> {
  final UdhaariDao _dao;
  final Ref _ref;
  late final Future<void> _initialLoad;

  UdhaariNotifier(this._dao, this._ref) : super([]) {
    _initialLoad = loadUdhaari();
  }

  Future<void> ensureLoaded() => _initialLoad;

  Future<void> loadUdhaari() async {
    try {
      final list = await _dao.getAll();
      if (mounted) state = list;
    } catch (_) {}
  }

  Future<void> addUdhaari({
    required String personName,
    String? phoneNumber,
    required double amount,
    required String type,
    required DateTime date,
    DateTime? dueDate,
    String? note,
    int? sourceTransactionId,
  }) async {
    final item = UdhaariModel(
      personName: personName.trim(),
      phoneNumber: phoneNumber?.trim(),
      sourceTransactionId: sourceTransactionId,
      amount: amount,
      type: type,
      date: date,
      dueDate: dueDate,
      note: note?.trim(),
      createdAt: DateTime.now(),
    );

    await _dao.insert(item);
    await loadUdhaari();
    await _ref.read(contactsProvider.notifier).loadContacts();
  }

  Future<void> updateUdhaari(UdhaariModel item) async {
    await _dao.update(item);
    await loadUdhaari();
    if (item.sourceTransactionId != null) {
      await _ref.read(transactionsProvider.notifier).loadTransactions();
    }
  }

  Future<void> deleteUdhaari(int id) async {
    await _dao.delete(id);
    await Future.wait([
      loadUdhaari(),
      _ref.read(transactionsProvider.notifier).loadTransactions(),
    ]);
  }

  Future<void> deletePerson(String personName) async {
    await _dao.deletePerson(personName);
    await Future.wait([
      loadUdhaari(),
      _ref.read(contactsProvider.notifier).loadContacts(),
      _ref.read(transactionsProvider.notifier).loadTransactions(),
    ]);
  }

  Future<void> updatePersonContact(String oldName, String newName, String? phoneNumber) async {
    await _dao.updatePersonContact(oldName, newName, phoneNumber);
    await loadUdhaari();
    await _ref.read(contactsProvider.notifier).loadContacts();
  }

  Future<void> settlePersonBalance(String personName, double netBalance, {String? phoneNumber}) async {
    if (netBalance.abs() < 0.01) return;

    final type = netBalance > 0 ? UdhaariType.taken : UdhaariType.given;
    final settleAmt = netBalance.abs();

    await addUdhaari(
      personName: personName,
      phoneNumber: phoneNumber,
      amount: settleAmt,
      type: type,
      date: DateTime.now(),
      note: 'Settlement Payment',
    );
  }
}

/// Person-Centric Khata Ledger Summary
class PersonLedgerSummary {
  final int? contactId;
  final String personName;
  final String? phoneNumber;
  final bool isPinned;
  final int totalGivenPaise;
  final int totalGotPaise;
  final int netBalancePaise;
  final double totalGiven;
  final double totalGot;
  final double netBalance;
  final int totalTransactions;
  final DateTime lastDate;
  final DateTime? nextDueDate;
  final bool isSettled;
  final List<UdhaariModel> entries;

  const PersonLedgerSummary({
    this.contactId,
    required this.personName,
    this.phoneNumber,
    this.isPinned = false,
    this.totalGivenPaise = 0,
    this.totalGotPaise = 0,
    this.netBalancePaise = 0,
    required this.totalGiven,
    required this.totalGot,
    required this.netBalance,
    required this.totalTransactions,
    required this.lastDate,
    this.nextDueDate,
    required this.isSettled,
    required this.entries,
  });
}

/// Derived Provider grouping all Udhaari entries by Person into Khata Ledgers
final personLedgersProvider = Provider<List<PersonLedgerSummary>>((ref) {
  final allEntries = ref.watch(udhaariProvider);
  final contacts = ref.watch(contactsProvider);
  if (allEntries.isEmpty) return [];

  final contactByLowerName = <String, ContactModel>{
    for (final c in contacts) c.name.trim().toLowerCase(): c,
  };

  final Map<String, List<UdhaariModel>> grouped = {};
  for (final item in allEntries) {
    final key = item.personName.trim().toLowerCase();
    if (key.isEmpty) continue;
    grouped.putIfAbsent(key, () => []).add(item);
  }

  final summaries = <PersonLedgerSummary>[];

  for (final entry in grouped.entries) {
    final list = [...entry.value]..sort((a, b) => a.date.compareTo(b.date));
    final contact = contactByLowerName[entry.key];
    final name = contact?.name ?? list.last.personName.trim();

    int givenPaise = 0;
    int gotPaise = 0;
    String? phone = contact?.phone;
    DateTime? latestDueDate;

    for (final item in list) {
      if ((phone == null || phone.trim().isEmpty) &&
          item.phoneNumber != null &&
          item.phoneNumber!.trim().isNotEmpty) {
        phone = item.phoneNumber!.trim();
      }
      if (item.dueDate != null) {
        if (latestDueDate == null || item.dueDate!.isAfter(latestDueDate)) {
          latestDueDate = item.dueDate;
        }
      }

      if (item.isGiven) {
        givenPaise += item.amountPaise;
      } else {
        gotPaise += item.amountPaise;
      }
    }

    final netPaise = givenPaise - gotPaise;
    final isSettled = netPaise == 0;

    summaries.add(PersonLedgerSummary(
      contactId: contact?.id ?? list.last.contactId,
      personName: name,
      phoneNumber: phone,
      isPinned: contact?.isPinned ?? false,
      totalGivenPaise: givenPaise,
      totalGotPaise: gotPaise,
      netBalancePaise: netPaise,
      totalGiven: givenPaise / 100.0,
      totalGot: gotPaise / 100.0,
      netBalance: netPaise / 100.0,
      totalTransactions: list.length,
      lastDate: list.last.date,
      nextDueDate: latestDueDate,
      isSettled: isSettled,
      entries: list,
    ));
  }

  summaries.sort((a, b) {
    if (a.isSettled != b.isSettled) {
      return a.isSettled ? 1 : -1;
    }
    return b.lastDate.compareTo(a.lastDate);
  });

  return summaries;
});
