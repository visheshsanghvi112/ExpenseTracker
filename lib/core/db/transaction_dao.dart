// lib/core/db/transaction_dao.dart

import 'package:sqflite/sqflite.dart';
import '../models/transaction_model.dart';
import 'database_helper.dart';

class TransactionDao {
  final DatabaseHelper _dbHelper;
  TransactionDao(this._dbHelper);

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
    } catch (e) {
      return -1;
    }
  }

  /// Bulk insert — returns count of successfully inserted rows without creating duplicates.
  Future<int> insertAll(List<TransactionModel> txs) async {
    if (txs.isEmpty) return 0;
    final db = await _db;

    final existingRows = await db.query(
      DatabaseHelper.tTransactions,
      columns: ['sms_hash', 'raw_sms'],
    );
    final existingHashes = <String>{};
    final existingRawSms = <String>{};

    for (final row in existingRows) {
      final h = row['sms_hash'] as String?;
      if (h != null && h.isNotEmpty) existingHashes.add(h);
      final raw = row['raw_sms'] as String?;
      if (raw != null && raw.isNotEmpty) existingRawSms.add(raw.trim());
    }

    int count = 0;
    final batch = db.batch();
    for (final tx in txs) {
      if (tx.smsHash != null && existingHashes.contains(tx.smsHash)) continue;
      if (tx.rawSms != null && existingRawSms.contains(tx.rawSms!.trim())) continue;

      if (tx.smsHash != null) existingHashes.add(tx.smsHash!);
      if (tx.rawSms != null) existingRawSms.add(tx.rawSms!.trim());

      batch.insert(
        DatabaseHelper.tTransactions,
        tx.toMap()..remove('id'),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    final results = await batch.commit(noResult: false);
    for (final r in results) {
      if (r != null && (r as int) > 0) count++;
    }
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
      where: where,
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'date DESC',
      limit: limit,
      offset: offset,
    );
    return maps.map(TransactionModel.fromMap).toList();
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

  /// Sum of debits for a given month
  Future<double> getTotalDebitForMonth(int year, int month) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1)
        .subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final result = await db.rawQuery(
      '''SELECT COALESCE(SUM(amount), 0) as total FROM ${DatabaseHelper.tTransactions}
         WHERE type = 'debit' AND date >= ? AND date <= ?''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return (result.first['total'] as num).toDouble();
  }

  /// Sum of credits for a given month
  Future<double> getTotalCreditForMonth(int year, int month) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1)
        .subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final result = await db.rawQuery(
      '''SELECT COALESCE(SUM(amount), 0) as total FROM ${DatabaseHelper.tTransactions}
         WHERE type = 'credit' AND date >= ? AND date <= ?''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    return (result.first['total'] as num).toDouble();
  }

  /// Category-wise spend for a given month (debits only)
  Future<Map<int, double>> getCategorySpendForMonth(
      int year, int month) async {
    final from = DateTime(year, month, 1);
    final to = DateTime(year, month + 1, 1)
        .subtract(const Duration(milliseconds: 1));
    final db = await _db;
    final result = await db.rawQuery(
      '''SELECT category_id, COALESCE(SUM(amount), 0) as total
         FROM ${DatabaseHelper.tTransactions}
         WHERE type = 'debit' AND date >= ? AND date <= ?
         GROUP BY category_id''',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    );
    final map = <int, double>{};
    for (final row in result) {
      final catId = row['category_id'] as int?;
      final total = (row['total'] as num).toDouble();
      map[catId ?? -1] = total;
    }
    return map;
  }

  /// Last 6 months monthly totals (for trend chart)
  Future<List<Map<String, dynamic>>> getMonthlyTotals(int monthCount) async {
    final db = await _db;
    final now = DateTime.now();
    final results = <Map<String, dynamic>>[];
    for (int i = monthCount - 1; i >= 0; i--) {
      final d = DateTime(now.year, now.month - i, 1);
      final from = DateTime(d.year, d.month, 1);
      final to = DateTime(d.year, d.month + 1, 1)
          .subtract(const Duration(milliseconds: 1));
      final r = await db.rawQuery(
        '''SELECT
             COALESCE(SUM(CASE WHEN type='debit' THEN amount ELSE 0 END), 0) as debit,
             COALESCE(SUM(CASE WHEN type='credit' THEN amount ELSE 0 END), 0) as credit
           FROM ${DatabaseHelper.tTransactions}
           WHERE date >= ? AND date <= ?''',
        [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
      );
      results.add({
        'year': d.year,
        'month': d.month,
        'debit': (r.first['debit'] as num).toDouble(),
        'credit': (r.first['credit'] as num).toDouble(),
      });
    }
    return results;
  }

  // ─────────────────────────────────────────────
  // UPDATE
  // ─────────────────────────────────────────────

  Future<int> update(TransactionModel tx) async {
    final db = await _db;
    return await db.update(
      DatabaseHelper.tTransactions,
      tx.toMap(),
      where: 'id = ?',
      whereArgs: [tx.id],
    );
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
