// lib/core/db/udhaari_dao.dart

import 'package:sqflite/sqflite.dart';
import '../models/udhaari_model.dart';
import 'contact_dao.dart';
import 'database_helper.dart';

class UdhaariDao {
  final DatabaseHelper _dbHelper;
  final ContactDao _contactDao;

  UdhaariDao(this._dbHelper) : _contactDao = ContactDao(_dbHelper);

  static const _joinSelect = '''
    SELECT
      u.id,
      u.contact_id,
      c.name AS person_name,
      c.phone AS phone_number,
      u.source_transaction_id,
      u.amount_paise,
      u.type,
      u.date,
      u.due_date,
      u.note,
      u.created_at
    FROM ${DatabaseHelper.tUdhaari} u
    INNER JOIN ${DatabaseHelper.tContacts} c ON c.id = u.contact_id
  ''';

  Future<int> insert(UdhaariModel item) async {
    final db = await _dbHelper.database;
    final contactId = item.contactId ??
        await _contactDao.getOrCreateByName(
          item.personName,
          phone: item.phoneNumber,
          executor: db,
        );
    final map = item.copyWith(contactId: contactId).toMap()..remove('id');
    return await db.insert(DatabaseHelper.tUdhaari, map);
  }

  Future<List<UdhaariModel>> getAll() async {
    final db = await _dbHelper.database;
    final maps = await db.rawQuery('$_joinSelect ORDER BY u.date DESC, u.id DESC');
    return maps.map(UdhaariModel.fromMap).toList();
  }

  Future<List<UdhaariModel>> getByPerson(String personName) async {
    final db = await _dbHelper.database;
    final maps = await db.rawQuery(
      '$_joinSelect WHERE LOWER(c.name) = ? ORDER BY u.date ASC, u.id ASC',
      [personName.trim().toLowerCase()],
    );
    return maps.map(UdhaariModel.fromMap).toList();
  }

  Future<List<UdhaariModel>> getBySourceTransactionId(int sourceTxId) async {
    final db = await _dbHelper.database;
    final maps = await db.rawQuery(
      '$_joinSelect WHERE u.source_transaction_id = ? ORDER BY u.id ASC',
      [sourceTxId],
    );
    return maps.map(UdhaariModel.fromMap).toList();
  }

  Future<int> getLinkedSplitSumPaise(int sourceTxId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(amount_paise), 0) AS total FROM ${DatabaseHelper.tUdhaari} WHERE source_transaction_id = ?',
      [sourceTxId],
    );
    return (rows.first['total'] as num).toInt();
  }

  Future<void> _syncLinkedTransactionShare(DatabaseExecutor txn, int sourceTxId) async {
    final txRows = await txn.query(
      DatabaseHelper.tTransactions,
      columns: ['amount_paise'],
      where: 'id = ?',
      whereArgs: [sourceTxId],
      limit: 1,
    );
    if (txRows.isEmpty) return;

    final txAmountPaise = (txRows.first['amount_paise'] as num).toInt();
    final sumRows = await txn.rawQuery(
      'SELECT COALESCE(SUM(amount_paise), 0) AS total FROM ${DatabaseHelper.tUdhaari} WHERE source_transaction_id = ?',
      [sourceTxId],
    );
    final linkedSumPaise = (sumRows.first['total'] as num).toInt();

    if (linkedSumPaise > txAmountPaise) {
      throw ArgumentError(
        'Split total ($linkedSumPaise paise) exceeds linked expense ($txAmountPaise paise).',
      );
    }

    final int? nextMyShare = linkedSumPaise == 0 ? null : (txAmountPaise - linkedSumPaise);
    await txn.update(
      DatabaseHelper.tTransactions,
      {'my_share_paise': nextMyShare},
      where: 'id = ?',
      whereArgs: [sourceTxId],
    );
  }

  Future<int> update(UdhaariModel item) async {
    final db = await _dbHelper.database;
    return await db.transaction((txn) async {
      int? oldSourceTxId;
      if (item.id != null) {
        final prev = await txn.query(
          DatabaseHelper.tUdhaari,
          columns: ['source_transaction_id'],
          where: 'id = ?',
          whereArgs: [item.id],
          limit: 1,
        );
        if (prev.isNotEmpty) {
          oldSourceTxId = prev.first['source_transaction_id'] as int?;
        }
      }

      final contactId = item.contactId ??
          await _contactDao.getOrCreateByName(
            item.personName,
            phone: item.phoneNumber,
            executor: txn,
          );
      final updatedCount = await txn.update(
        DatabaseHelper.tUdhaari,
        item.copyWith(contactId: contactId).toMap(),
        where: 'id = ?',
        whereArgs: [item.id],
      );

      if (oldSourceTxId != null) {
        await _syncLinkedTransactionShare(txn, oldSourceTxId);
      }
      if (item.sourceTransactionId != null && item.sourceTransactionId != oldSourceTxId) {
        await _syncLinkedTransactionShare(txn, item.sourceTransactionId!);
      }
      return updatedCount;
    });
  }

  Future<int> delete(int id) async {
    final db = await _dbHelper.database;
    return await db.transaction((txn) async {
      final existing = await txn.query(
        DatabaseHelper.tUdhaari,
        columns: ['source_transaction_id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      final sourceTxId = existing.isNotEmpty
          ? existing.first['source_transaction_id'] as int?
          : null;

      final deleted = await txn.delete(
        DatabaseHelper.tUdhaari,
        where: 'id = ?',
        whereArgs: [id],
      );

      if (sourceTxId != null) {
        await _syncLinkedTransactionShare(txn, sourceTxId);
      }
      return deleted;
    });
  }

  /// Deletes the contact row, which cascades to all linked udhaari entries via ON DELETE CASCADE,
  /// and recalculates `my_share_paise` on any affected split parent transactions.
  Future<int> deletePerson(String personName) async {
    final db = await _dbHelper.database;
    final lowerName = personName.trim().toLowerCase();
    return await db.transaction((txn) async {
      final linkedRows = await txn.rawQuery(
        '''SELECT DISTINCT u.source_transaction_id
           FROM ${DatabaseHelper.tUdhaari} u
           INNER JOIN ${DatabaseHelper.tContacts} c ON c.id = u.contact_id
           WHERE LOWER(c.name) = ? AND u.source_transaction_id IS NOT NULL''',
        [lowerName],
      );
      final affectedTxIds = <int>[
        for (final r in linkedRows)
          if (r['source_transaction_id'] is int) r['source_transaction_id'] as int,
      ];

      final deleted = await txn.delete(
        DatabaseHelper.tContacts,
        where: 'LOWER(name) = ?',
        whereArgs: [lowerName],
      );

      for (final txId in affectedTxIds) {
        await _syncLinkedTransactionShare(txn, txId);
      }
      return deleted;
    });
  }

  Future<void> updatePersonContact(String oldName, String newName, String? phoneNumber) async {
    final db = await _dbHelper.database;
    final oldContact = await _contactDao.getByName(oldName, executor: db);
    final oldId = oldContact?.id;
    if (oldId == null) return;

    final cleanNew = newName.trim();
    if (cleanNew.isEmpty) return;
    final cleanPhone = (phoneNumber != null && phoneNumber.trim().isNotEmpty)
        ? phoneNumber.trim()
        : null;

    // If renaming onto another existing contact, merge udhaari rows cleanly then remove old contact
    final existingTarget = await _contactDao.getByName(cleanNew, executor: db);
    if (existingTarget != null && existingTarget.id != oldId) {
      await db.transaction((txn) async {
        await txn.update(
          DatabaseHelper.tUdhaari,
          {'contact_id': existingTarget.id},
          where: 'contact_id = ?',
          whereArgs: [oldId],
        );
        if (cleanPhone != null) {
          await txn.update(
            DatabaseHelper.tContacts,
            {'phone': cleanPhone},
            where: 'id = ?',
            whereArgs: [existingTarget.id],
          );
        }
        await txn.delete(
          DatabaseHelper.tContacts,
          where: 'id = ?',
          whereArgs: [oldId],
        );
      });
      return;
    }

    await _contactDao.updateContact(oldId, cleanNew, cleanPhone);
  }

  Future<int> deleteAll() async {
    final db = await _dbHelper.database;
    return await db.delete(DatabaseHelper.tUdhaari);
  }
}
