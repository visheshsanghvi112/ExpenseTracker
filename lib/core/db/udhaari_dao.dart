// lib/core/db/udhaari_dao.dart

import 'database_helper.dart';
import '../models/udhaari_model.dart';

class UdhaariDao {
  final DatabaseHelper _dbHelper;

  UdhaariDao(this._dbHelper);

  Future<int> insert(UdhaariModel item) async {
    final db = await _dbHelper.database;
    return await db.insert('udhaari', item.toMap()..remove('id'));
  }

  Future<List<UdhaariModel>> getAll() async {
    final db = await _dbHelper.database;
    final maps = await db.query('udhaari', orderBy: 'date DESC');
    return maps.map((m) => UdhaariModel.fromMap(m)).toList();
  }

  Future<List<UdhaariModel>> getByPerson(String personName) async {
    final db = await _dbHelper.database;
    final maps = await db.query(
      'udhaari',
      where: 'LOWER(TRIM(person_name)) = ?',
      whereArgs: [personName.trim().toLowerCase()],
      orderBy: 'date ASC',
    );
    return maps.map((m) => UdhaariModel.fromMap(m)).toList();
  }

  Future<int> update(UdhaariModel item) async {
    final db = await _dbHelper.database;
    return await db.update(
      'udhaari',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> delete(int id) async {
    final db = await _dbHelper.database;
    return await db.delete(
      'udhaari',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deletePerson(String personName) async {
    final db = await _dbHelper.database;
    return await db.delete(
      'udhaari',
      where: 'LOWER(TRIM(person_name)) = ?',
      whereArgs: [personName.trim().toLowerCase()],
    );
  }

  Future<int> toggleSettled(UdhaariModel item) async {
    final updated = item.copyWith(
      isSettled: !item.isSettled,
      settledDate: !item.isSettled ? DateTime.now() : null,
    );
    return await update(updated);
  }

  Future<int> deleteAll() async {
    final db = await _dbHelper.database;
    return await db.delete('udhaari');
  }
}
