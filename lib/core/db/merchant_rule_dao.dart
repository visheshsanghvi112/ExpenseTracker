// lib/core/db/merchant_rule_dao.dart

import 'package:sqflite/sqflite.dart';
import '../models/merchant_rule_model.dart';
import 'database_helper.dart';

class MerchantRuleDao {
  final DatabaseHelper _dbHelper;
  MerchantRuleDao(this._dbHelper);

  Future<Database> get _db => _dbHelper.database;

  Future<int> insertOrUpdate(MerchantRuleModel rule) async {
    final db = await _db;
    final cleanPattern = rule.pattern.trim().toLowerCase();
    
    final existing = await db.query(
      DatabaseHelper.tMerchantRules,
      where: 'pattern = ?',
      whereArgs: [cleanPattern],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final id = existing.first['id'] as int;
      await db.update(
        DatabaseHelper.tMerchantRules,
        {
          'merchant_name': rule.merchantName.trim(),
          'category_id': rule.categoryId,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    } else {
      return await db.insert(
        DatabaseHelper.tMerchantRules,
        rule.toMap()..remove('id'),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<List<MerchantRuleModel>> getAll() async {
    final db = await _db;
    final maps = await db.query(
      DatabaseHelper.tMerchantRules,
      orderBy: 'updated_at DESC',
    );
    return maps.map(MerchantRuleModel.fromMap).toList();
  }

  Future<MerchantRuleModel?> findMatchingRule(String query) async {
    final db = await _db;
    final lower = query.trim().toLowerCase();
    if (lower.isEmpty) return null;

    final rules = await getAll();
    for (final rule in rules) {
      if (lower.contains(rule.pattern) || rule.pattern.contains(lower)) {
        return rule;
      }
    }
    return null;
  }

  Future<int> delete(int id) async {
    final db = await _db;
    return await db.delete(
      DatabaseHelper.tMerchantRules,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
