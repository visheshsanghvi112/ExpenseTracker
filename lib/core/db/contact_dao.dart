// lib/core/db/contact_dao.dart

import 'package:sqflite/sqflite.dart';
import '../models/contact_model.dart';
import 'database_helper.dart';

class ContactDao {
  final DatabaseHelper _dbHelper;
  ContactDao(this._dbHelper);

  Future<Database> get _db => _dbHelper.database;

  Future<List<ContactModel>> getAll() async {
    final db = await _db;
    final maps = await db.query(
      DatabaseHelper.tContacts,
      orderBy: 'is_pinned DESC, name COLLATE NOCASE ASC',
    );
    return maps.map(ContactModel.fromMap).toList();
  }

  Future<ContactModel?> getByName(String name, {DatabaseExecutor? executor}) async {
    final db = executor ?? await _db;
    final clean = name.trim();
    if (clean.isEmpty) return null;
    final maps = await db.query(
      DatabaseHelper.tContacts,
      where: 'LOWER(name) = ?',
      whereArgs: [clean.toLowerCase()],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return ContactModel.fromMap(maps.first);
  }

  /// Resolves a contact case-insensitively or inserts a new one.
  /// If [phone] is non-empty and the existing contact has a different/empty phone, updates it.
  Future<int> getOrCreateByName(
    String rawName, {
    String? phone,
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await _db;
    final cleanName = rawName.trim().isEmpty ? 'Unknown' : rawName.trim();
    final cleanPhone = (phone != null && phone.trim().isNotEmpty) ? phone.trim() : null;

    final existing = await getByName(cleanName, executor: db);
    if (existing != null && existing.id != null) {
      if (cleanPhone != null && cleanPhone != existing.phone) {
        await db.update(
          DatabaseHelper.tContacts,
          {'phone': cleanPhone},
          where: 'id = ?',
          whereArgs: [existing.id],
        );
      }
      return existing.id!;
    }

    return await db.insert(
      DatabaseHelper.tContacts,
      ContactModel(
        name: cleanName,
        phone: cleanPhone,
        isPinned: false,
        createdAt: DateTime.now(),
      ).toMap()
        ..remove('id'),
    );
  }

  Future<int> insert(ContactModel contact) async {
    final db = await _db;
    return await db.insert(
      DatabaseHelper.tContacts,
      contact.toMap()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> togglePin(int contactId, bool isPinned) async {
    final db = await _db;
    await db.update(
      DatabaseHelper.tContacts,
      {'is_pinned': isPinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [contactId],
    );
  }

  Future<void> updateContact(int contactId, String newName, String? phone) async {
    final db = await _db;
    final cleanName = newName.trim();
    if (cleanName.isEmpty) return;
    final cleanPhone = (phone != null && phone.trim().isNotEmpty) ? phone.trim() : null;
    await db.update(
      DatabaseHelper.tContacts,
      {
        'name': cleanName,
        'phone': cleanPhone,
      },
      where: 'id = ?',
      whereArgs: [contactId],
    );
  }

  Future<int> delete(int contactId) async {
    final db = await _db;
    return await db.delete(
      DatabaseHelper.tContacts,
      where: 'id = ?',
      whereArgs: [contactId],
    );
  }
}
