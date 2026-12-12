// lib/core/db/transaction_dao.dart

import 'package:sqflite/sqflite.dart';
import '../models/transaction_model.dart';
import '../models/udhaari_model.dart';
import 'contact_dao.dart';
import 'database_helper.dart';

class SplitAllocationInput {
  final String personName;
  final String? phone;
  final int amountPaise;

  const SplitAllocationInput({
    required this.personName,
    this.phone,
    required this.amountPaise,
  });
}

class MonthlySqlSummary {
  final double totalDebit;
  final double totalCredit;
  final Map<int, double> categorySpend;

  const MonthlySqlSummary({
    required this.totalDebit,
    required this.totalCredit,
    required this.categorySpend,
  });
}

class TransactionDao {
  final DatabaseHelper _dbHelper;
  TransactionDao(this._dbHelper);

  static const List<String> _lightColumns = [
    'id',
    'amount_paise',
    'my_share_paise',
    'type',
    'category_id',
    'merchant',
    'note',
    'account_last4',
    'source',
    'sms_hash',
    'date',
    'created_at',
    'available_balance_paise',
    'needs_review',
    'parser_version',
    'is_user_locked',
  ];

  Future<Database> get _db => _dbHelper.database;

  // ─────────────────────────────────────────────
  // INSERT
  // ─────────────────────────────────────────────

  /// Insert a single transaction. Returns the new row id.
  /// Returns -1 if a duplicate sms_hash or raw_sms already exists.
  Future<int> insert(TransactionModel tx) async {
    final db = await _db;
    try {
      if (tx.rawSms != null && tx.rawSms!.trim().isNotEmpty) {
        final existing = await db.query(
          DatabaseHelper.tTransactions,
          columns: ['id'],
          where: 'raw_sms = ? OR (sms_hash IS NOT NULL AND sms_hash = ?)',
          whereArgs: [tx.rawSms!.trim(), tx.smsHash ?? ''],
          limit: 1,
        );
        if (existing.isNotEmpty) return -1;
      }
      return await db.insert(
        DatabaseHelper.tTransactions,
        tx.toMap()..remove('id'),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (_) {
      return -1;
    }
  }

  /// Bulk insert — returns count of successfully inserted rows without creating duplicates.
  Future<int> insertAll(List<TransactionModel> txs) async {
    if (txs.isEmpty) return 0;
    final db = await _db;

    final existingRows = await db.query(
      DatabaseHelper.tTransactions,
      columns: ['sms_hash'],
      where: 'sms_hash IS NOT NULL',
    );
    final existingHashes = <String>{
      for (final row in existingRows)
        if ((row['sms_hash'] as String?)?.isNotEmpty ?? false) row['sms_hash'] as String,
    };

    final toInsert = <TransactionModel>[];
    for (final tx in txs) {
      if (tx.smsHash != null && existingHashes.contains(tx.smsHash)) continue;
      if (tx.smsHash != null) existingHashes.add(tx.smsHash!);
      toInsert.add(tx);
    }

    if (toInsert.isEmpty) return 0;

    int count = 0;
    const chunkSize = 500;
    await db.transaction((txn) async {
      for (int i = 0; i < toInsert.length; i += chunkSize) {
        final end = (i + chunkSize) > toInsert.length ? toInsert.length : i + chunkSize;
        final batch = txn.batch();
        for (int j = i; j < end; j++) {
          batch.insert(
            DatabaseHelper.tTransactions,
            toInsert[j].toMap()..remove('id'),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        final results = await batch.commit(noResult: false);
        for (final r in results) {
          if (r != null && (r as int) > 0) count++;
        }
      }
    });
    return count;
  }

  // ─────────────────────────────────────────────
  // READ
  // ─────────────────────────────────────────────

  Future<List<TransactionModel>> getAll({
    String? type,
    int? categoryId,
    DateTime? from,
    DateTime? to,
    String? searchQuery,
    int? limit,
    int offset = 0,
    bool includeRawSms = false,
  }) async {
    final db = await _db;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (type != null) {
      conditions.add('type = ?');
      args.add(type);
    }
    if (categoryId != null) {
      conditions.add('category_id = ?');
      args.add(categoryId);
    }
    if (from != null) {
      conditions.add('date >= ?');
      args.add(from.millisecondsSinceEpoch);
    }
    if (to != null) {
      conditions.add('date <= ?');
      args.add(to.millisecondsSinceEpoch);
    }
    if (searchQuery != null && searchQuery.isNotEmpty) {
      conditions.add('(merchant LIKE ? OR note LIKE ?)');
      args.addAll(['%$searchQuery%', '%$searchQuery%']);
    }

    final where = conditions.isEmpty ? null : conditions.join(' AND ');
    final maps = await db.query(
      DatabaseHelper.tTransactions,
      columns: includeRawSms ? null : _lightColumns,
      where: where,
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'date DESC',
      limit: limit,
      offset: offset,
    );
    return maps.map(TransactionModel.fromMap).toList();
  }

  /// Lazily loads raw SMS payload only when inspecting a single transaction.
  Future<String?> getRawSmsById(int id) async {
    final db = await _db;
    final maps = await db.query(
      DatabaseHelper.tTransactions,
      columns: ['raw_sms'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return maps.first['raw_sms'] as String?;
  }

  /// Computes monthly debit (net share), credit, and per-category breakdown in SQL.
  Future<MonthlySqlSummary> getMonthlySummarySql(
    int year,
    int month, {
    bool manualOnly = false,
  }) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1).subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final sourceClause = manualOnly ? " AND source = 'manual'" : '';
    final rows = await db.rawQuery(
      '''SELECT
           type,
           category_id,
           COALESCE(SUM(CASE WHEN type = 'debit' THEN COALESCE(my_share_paise, amount_paise) ELSE amount_paise END), 0) AS total
         FROM ${DatabaseHelper.tTransactions}
         WHERE date >= ? AND date <= ?$sourceClause
         GROUP BY type, category_id''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );

    int debitPaise = 0;
    int creditPaise = 0;
    final catSpend = <int, double>{};
    for (final row in rows) {
      final type = row['type'] as String;
      final total = (row['total'] as num).toInt();
      if (type == TransactionType.debit) {
        debitPaise += total;
        final catKey = (row['category_id'] as int?) ?? -1;
        catSpend[catKey] = (catSpend[catKey] ?? 0.0) + (total / 100.0);
      } else {
        creditPaise += total;
      }
    }
    return MonthlySqlSummary(
      totalDebit: debitPaise / 100.0,
      totalCredit: creditPaise / 100.0,
      categorySpend: catSpend,
    );
  }

  /// Full-rescan reconciliation: updates unlocked SMS rows with upgraded parser output,
  /// inserts newly recognized transactions, and deletes unlocked SMS rows that the new
  /// parser rejects as non-financial spam — while preserving manual, split, and user-locked rows.
  Future<({int added, int updated, int pruned})> reconcileFullSmsRescan(
    List<TransactionModel> parsedTxs, {
    DateTime? sinceDate,
  }) async {
    final db = await _db;
    final parsedByHash = <String, TransactionModel>{};
    for (final tx in parsedTxs) {
      final h = tx.smsHash;
      if (h != null && h.isNotEmpty) {
        parsedByHash.putIfAbsent(h, () => tx);
      }
    }

    int added = 0;
    int updated = 0;
    int pruned = 0;

    await db.transaction((txn) async {
      final existingSms = await txn.query(
        DatabaseHelper.tTransactions,
        columns: ['id', 'sms_hash', 'is_user_locked', 'parser_version'],
        where: sinceDate != null ? "source = 'sms' AND date >= ?" : "source = 'sms'",
        whereArgs: sinceDate != null ? [sinceDate.millisecondsSinceEpoch] : null,
      );

      final splitRows = await txn.rawQuery(
        'SELECT DISTINCT source_transaction_id FROM ${DatabaseHelper.tUdhaari} WHERE source_transaction_id IS NOT NULL',
      );
      final splitLockedIds = <int>{
        for (final r in splitRows)
          if (r['source_transaction_id'] is int) r['source_transaction_id'] as int,
      };

      final existingHashes = <String>{};
      final idsToDelete = <int>[];
      final rowsToUpdate = <({int id, TransactionModel tx})>[];

      for (final row in existingSms) {
        final id = row['id'] as int;
        final hash = row['sms_hash'] as String?;
        final isLocked = (row['is_user_locked'] as int? ?? 0) == 1 || splitLockedIds.contains(id);

        if (hash != null && hash.isNotEmpty) {
          existingHashes.add(hash);
          final fresh = parsedByHash[hash];
          if (fresh == null) {
            if (!isLocked) {
              idsToDelete.add(id);
            }
          } else if (!isLocked) {
            rowsToUpdate.add((id: id, tx: fresh));
          }
        }
      }

      const chunk = 400;
      for (int i = 0; i < idsToDelete.length; i += chunk) {
        final slice = idsToDelete.sublist(
          i,
          (i + chunk) > idsToDelete.length ? idsToDelete.length : i + chunk,
        );
        final placeholders = List.filled(slice.length, '?').join(',');
        pruned += await txn.delete(
          DatabaseHelper.tTransactions,
          where: 'id IN ($placeholders)',
          whereArgs: slice,
        );
      }

      if (rowsToUpdate.isNotEmpty) {
        final batch = txn.batch();
        for (final item in rowsToUpdate) {
          batch.update(
            DatabaseHelper.tTransactions,
            {
              'merchant': item.tx.merchant,
              'category_id': item.tx.categoryId,
              'account_last4': item.tx.accountLast4,
              'available_balance_paise': item.tx.availableBalancePaise,
              'needs_review': item.tx.needsReview ? 1 : 0,
              'parser_version': item.tx.parserVersion,
            },
            where: 'id = ?',
            whereArgs: [item.id],
          );
          updated++;
        }
        await batch.commit(noResult: true);
      }

      final toInsert = <TransactionModel>[];
      for (final tx in parsedTxs) {
        final h = tx.smsHash;
        if (h != null && existingHashes.contains(h)) continue;
        if (h != null) existingHashes.add(h);
        toInsert.add(tx);
      }

      for (int i = 0; i < toInsert.length; i += chunk) {
        final end = (i + chunk) > toInsert.length ? toInsert.length : i + chunk;
        final batch = txn.batch();
        for (int j = i; j < end; j++) {
          batch.insert(
            DatabaseHelper.tTransactions,
            toInsert[j].toMap()..remove('id'),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        final res = await batch.commit(noResult: false);
        for (final r in res) {
          if (r != null && (r as int) > 0) added++;
        }
      }
    });

    return (added: added, updated: updated, pruned: pruned);
  }

  Future<TransactionModel?> getById(int id) async {
    final db = await _db;
    final maps = await db.query(
      DatabaseHelper.tTransactions,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return TransactionModel.fromMap(maps.first);
  }

  /// Sum of personal debits for a given month (uses net share when split)
  Future<double> getTotalDebitForMonth(int year, int month) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1).subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final result = await db.rawQuery(
      '''SELECT COALESCE(SUM(COALESCE(my_share_paise, amount_paise)), 0) as total
         FROM ${DatabaseHelper.tTransactions}
         WHERE type = 'debit' AND date >= ? AND date <= ?''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return (result.first['total'] as num).toDouble() / 100.0;
  }

  /// Sum of credits for a given month
  Future<double> getTotalCreditForMonth(int year, int month) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1).subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final result = await db.rawQuery(
      '''SELECT COALESCE(SUM(amount_paise), 0) as total
         FROM ${DatabaseHelper.tTransactions}
         WHERE type = 'credit' AND date >= ? AND date <= ?''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return (result.first['total'] as num).toDouble() / 100.0;
  }

  /// Category-wise spend for a given month (uses personal share when split)
  Future<Map<int, double>> getCategorySpendForMonth(int year, int month) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1).subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final result = await db.rawQuery(
      '''SELECT category_id, COALESCE(SUM(COALESCE(my_share_paise, amount_paise)), 0) as total
         FROM ${DatabaseHelper.tTransactions}
         WHERE type = 'debit' AND date >= ? AND date <= ?
         GROUP BY category_id''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    final map = <int, double>{};
    for (final row in result) {
      final catId = row['category_id'] as int?;
      final total = (row['total'] as num).toDouble() / 100.0;
      map[catId ?? -1] = total;
    }
    return map;
  }

  /// Last N months monthly totals
  Future<List<Map<String, dynamic>>> getMonthlyTotals(int monthCount) async {
    final db = await _db;
    final now = DateTime.now();
    final results = <Map<String, dynamic>>[];
    for (int i = monthCount - 1; i >= 0; i--) {
      final d = DateTime(now.year, now.month - i, 1);
      final from = DateTime(d.year, d.month, 1);
      final to = DateTime(d.year, d.month + 1, 1).subtract(const Duration(milliseconds: 1));
      final r = await db.rawQuery(
        '''SELECT
             COALESCE(SUM(CASE WHEN type='debit' THEN COALESCE(my_share_paise, amount_paise) ELSE 0 END), 0) as debit,
             COALESCE(SUM(CASE WHEN type='credit' THEN amount_paise ELSE 0 END), 0) as credit
           FROM ${DatabaseHelper.tTransactions}
           WHERE date >= ? AND date <= ?''',
        [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      );
      results.add({
        'year': d.year,
        'month': d.month,
        'debit': (r.first['debit'] as num).toDouble() / 100.0,
        'credit': (r.first['credit'] as num).toDouble() / 100.0,
      });
    }
    return results;
  }

  // ─────────────────────────────────────────────
  // UPDATE & ATOMIC SPLITS
  // ─────────────────────────────────────────────

  Future<int> update(TransactionModel tx) async {
    final db = await _db;
    final map = tx.toMap();
    if (tx.rawSms == null) {
      map.remove('raw_sms');
    }
    return await db.update(
      DatabaseHelper.tTransactions,
      map,
      where: 'id = ?',
      whereArgs: [tx.id],
    );
  }

  Future<void> updateMany(List<TransactionModel> txs) async {
    if (txs.isEmpty) return;
    final db = await _db;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final tx in txs) {
        if (tx.id == null) continue;
        final map = tx.toMap();
        if (tx.rawSms == null) {
          map.remove('raw_sms');
        }
        batch.update(
          DatabaseHelper.tTransactions,
          map,
          where: 'id = ?',
          whereArgs: [tx.id],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Atomically replaces any existing Khatabook splits linked to [transaction]
  /// and updates `transactions.my_share_paise` inside one SQLite transaction.
  Future<void> saveSplit({
    required TransactionModel transaction,
    required int? mySharePaise,
    required List<SplitAllocationInput> splits,
    String? splitNote,
  }) async {
    if (transaction.id == null) {
      throw ArgumentError('Cannot split an unsaved transaction without an id');
    }
    final txId = transaction.id!;
    final totalSplitPaise = splits.fold<int>(0, (sum, s) => sum + s.amountPaise);
    if (totalSplitPaise > transaction.amountPaise) {
      throw ArgumentError('Split total ($totalSplitPaise) exceeds transaction amount (${transaction.amountPaise})');
    }
    if (mySharePaise != null && mySharePaise < 0) {
      throw ArgumentError('Personal share cannot be negative');
    }

    final db = await _db;
    final contactDao = ContactDao(_dbHelper);
    final label = (splitNote != null && splitNote.trim().isNotEmpty)
        ? splitNote.trim()
        : 'Split: ${transaction.merchant ?? transaction.note ?? 'Expense'}';

    await db.transaction((txn) async {
      // Remove previous split entries linked to this transaction
      await txn.delete(
        DatabaseHelper.tUdhaari,
        where: 'source_transaction_id = ?',
        whereArgs: [txId],
      );

      // Insert new Khatabook entries for each selected person
      final now = DateTime.now();
      for (final s in splits) {
        if (s.amountPaise <= 0) continue;
        final contactId = await contactDao.getOrCreateByName(
          s.personName,
          phone: s.phone,
          executor: txn,
        );
        await txn.insert(
          DatabaseHelper.tUdhaari,
          UdhaariModel(
            contactId: contactId,
            personName: s.personName.trim(),
            phoneNumber: s.phone,
            sourceTransactionId: txId,
            amountPaise: s.amountPaise,
            type: UdhaariType.given,
            date: transaction.date,
            note: label,
            createdAt: now,
          ).toMap()
            ..remove('id'),
        );
      }

      await txn.update(
        DatabaseHelper.tTransactions,
        {'my_share_paise': mySharePaise, 'is_user_locked': 1},
        where: 'id = ?',
        whereArgs: [txId],
      );
    });
  }

  /// Removes all Khatabook splits linked to [txId] and resets `my_share_paise = NULL`.
  Future<void> clearSplit(int txId) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        DatabaseHelper.tUdhaari,
        where: 'source_transaction_id = ?',
        whereArgs: [txId],
      );
      await txn.update(
        DatabaseHelper.tTransactions,
        {'my_share_paise': null},
        where: 'id = ?',
        whereArgs: [txId],
      );
    });
  }

  // ─────────────────────────────────────────────
  // DELETE
  // ─────────────────────────────────────────────

  Future<int> delete(int id) async {
    final db = await _db;
    return await db.delete(
      DatabaseHelper.tTransactions,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Deletes all unlocked, unsplit SMS transactions whose raw payload matches [pattern]
  /// (case-insensitive substring), leaving manual, user-locked, and split transactions intact.
  Future<int> deleteUnlockedSmsMatchingPattern(String pattern) async {
    final clean = pattern.trim().toLowerCase();
    if (clean.length < 4) return 0;
    final escaped = clean
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
    final db = await _db;
    return await db.delete(
      DatabaseHelper.tTransactions,
      where:
          "source = 'sms' AND is_user_locked = 0 AND LOWER(COALESCE(raw_sms, '')) LIKE ? ESCAPE '\\' "
          'AND id NOT IN (SELECT DISTINCT source_transaction_id FROM ${DatabaseHelper.tUdhaari} WHERE source_transaction_id IS NOT NULL)',
      whereArgs: ['%$escaped%'],
    );
  }

  Future<int> deleteAll() async {
    final db = await _db;
    return await db.delete(DatabaseHelper.tTransactions);
  }

  /// Check if an SMS hash already exists (for dedup)
  Future<bool> smsHashExists(String hash) async {
    final db = await _db;
    final result = await db.query(
      DatabaseHelper.tTransactions,
      columns: ['id'],
      where: 'sms_hash = ?',
      whereArgs: [hash],
      limit: 1,
    );
    return result.isNotEmpty;
  }
}
