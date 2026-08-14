// lib/core/db/category_dao.dart

import 'package:sqflite/sqflite.dart';
import '../models/category_model.dart';
import 'database_helper.dart';

class CategoryDao {
  final DatabaseHelper _dbHelper;
  CategoryDao(this._dbHelper);

  Future<Database> get _db => _dbHelper.database;

  Future<int> insert(CategoryModel cat) async {
    final db = await _db;
    return await db.insert(
      DatabaseHelper.tCategories,
      cat.toMap()..remove('id'),
    );
  }

  Future<List<CategoryModel>> getAll() async {
    final db = await _db;
    final maps = await db.query(
      DatabaseHelper.tCategories,
      orderBy: 'is_default DESC, name ASC',
    );
    return maps.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel?> getById(int id) async {
    final db = await _db;
    final maps = await db.query(
      DatabaseHelper.tCategories,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return CategoryModel.fromMap(maps.first);
  }

  Future<int> update(CategoryModel cat) async {
    final db = await _db;
    return await db.update(
      DatabaseHelper.tCategories,
      cat.toMap(),
      where: 'id = ?',
      whereArgs: [cat.id],
    );
  }

  Future<int> delete(int id) async {
    final db = await _db;
    return await db.delete(
      DatabaseHelper.tCategories,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
