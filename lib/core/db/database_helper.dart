// lib/core/db/database_helper.dart

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/category_model.dart';

class DatabaseHelper {
  static const _dbName = 'expense_tracker.db';
  static const _dbVersion = 6;

  // Table names
  static const tTransactions = 'transactions';
  static const tCategories = 'categories';
  static const tContacts = 'contacts';
  static const tUdhaari = 'udhaari';
  static const tMerchantRules = 'merchant_rules';
  static const tAppSettings = 'app_settings';

  final String? _dbPathOverride;
  Database? _database;
  Future<Database>? _initFuture;

  DatabaseHelper({String? dbPathOverride}) : _dbPathOverride = dbPathOverride;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _initFuture ??= _initDatabase().then((db) {
      _database = db;
      return db;
    }).catchError((Object error, StackTrace stackTrace) {
      _initFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
    return _initFuture!;
  }

  Future<Database> _initDatabase() async {
    final path = _dbPathOverride ?? join(await getDatabasesPath(), _dbName);
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: (db) async {
        // Enable runtime foreign key enforcement AFTER onCreate/onUpgrade transactions finish
        await db.execute('PRAGMA foreign_keys = ON;');
        try {
          await db.rawQuery('PRAGMA journal_mode = WAL;');
          await db.rawQuery('PRAGMA synchronous = NORMAL;');
        } catch (_) {}
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tCategories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT NOT NULL DEFAULT '📦',
        color TEXT NOT NULL DEFAULT '#9E9E9E',
        keywords TEXT NOT NULL DEFAULT '[]',
        is_default INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE $tTransactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount_paise INTEGER NOT NULL,
        my_share_paise INTEGER,
        type TEXT NOT NULL,
        category_id INTEGER REFERENCES $tCategories(id) ON DELETE SET NULL,
        merchant TEXT,
        note TEXT,
        account_last4 TEXT,
        source TEXT NOT NULL DEFAULT 'manual',
        sms_hash TEXT UNIQUE,
        date INTEGER NOT NULL,
        raw_sms TEXT,
        created_at INTEGER NOT NULL,
        available_balance_paise INTEGER,
        needs_review INTEGER NOT NULL DEFAULT 0,
        parser_version INTEGER NOT NULL DEFAULT 1,
        is_user_locked INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE $tContacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE UNIQUE,
        phone TEXT,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tUdhaari (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        contact_id INTEGER NOT NULL REFERENCES $tContacts(id) ON DELETE CASCADE,
        source_transaction_id INTEGER REFERENCES $tTransactions(id) ON DELETE SET NULL,
        amount_paise INTEGER NOT NULL,
        type TEXT NOT NULL,
        date INTEGER NOT NULL,
        due_date INTEGER,
        note TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tMerchantRules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pattern TEXT NOT NULL UNIQUE,
        merchant_name TEXT NOT NULL,
        category_id INTEGER REFERENCES $tCategories(id) ON DELETE SET NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $tAppSettings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute(
        'CREATE INDEX idx_transactions_date ON $tTransactions(date DESC)');
    await db.execute(
        'CREATE INDEX idx_transactions_category ON $tTransactions(category_id)');
    await db.execute(
        'CREATE INDEX idx_transactions_month_type ON $tTransactions(type, date DESC)');
    await db.execute(
        'CREATE INDEX idx_merchant_rules_pattern ON $tMerchantRules(pattern)');
    await db.execute(
        'CREATE INDEX idx_udhaari_contact ON $tUdhaari(contact_id)');
    await db.execute(
        'CREATE INDEX idx_udhaari_source_tx ON $tUdhaari(source_transaction_id)');

    await _seedDefaultCategories(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $tMerchantRules (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          pattern TEXT NOT NULL UNIQUE,
          merchant_name TEXT NOT NULL,
          category_id INTEGER REFERENCES $tCategories(id) ON DELETE SET NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_merchant_rules_pattern ON $tMerchantRules(pattern)');
    }
    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE $tUdhaari ADD COLUMN phone_number TEXT');
      } catch (_) {}
      try {
        await db.execute('ALTER TABLE $tUdhaari ADD COLUMN due_date INTEGER');
      } catch (_) {}
      try {
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_udhaari_person ON $tUdhaari(person_name)');
      } catch (_) {}
    }
    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $tAppSettings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 5) {
      // 1. Create normalized contacts table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS $tContacts (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL COLLATE NOCASE UNIQUE,
          phone TEXT,
          is_pinned INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL
        )
      ''');

      // 2. Backfill contacts cleanly (guarding null/blank person_name and preserving non-null phone)
      await db.execute('''
        INSERT OR IGNORE INTO $tContacts (name, phone, is_pinned, created_at)
        SELECT
          COALESCE(NULLIF(TRIM(MAX(NULLIF(TRIM(person_name), ''))), ''), 'Unknown') AS name,
          MAX(NULLIF(TRIM(phone_number), '')) AS phone,
          0 AS is_pinned,
          MIN(created_at) AS created_at
        FROM $tUdhaari
        GROUP BY LOWER(COALESCE(NULLIF(TRIM(person_name), ''), 'Unknown'))
      ''');

      // 3. Rebuild transactions -> transactions_v5
      await db.execute('''
        CREATE TABLE transactions_v5 (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          amount_paise INTEGER NOT NULL,
          my_share_paise INTEGER,
          type TEXT NOT NULL,
          category_id INTEGER REFERENCES $tCategories(id) ON DELETE SET NULL,
          merchant TEXT,
          note TEXT,
          account_last4 TEXT,
          source TEXT NOT NULL DEFAULT 'manual',
          sms_hash TEXT UNIQUE,
          date INTEGER NOT NULL,
          raw_sms TEXT,
          created_at INTEGER NOT NULL,
          available_balance_paise INTEGER,
          needs_review INTEGER NOT NULL DEFAULT 0
        )
      ''');

      await db.execute('''
        INSERT INTO transactions_v5 (
          id, amount_paise, my_share_paise, type, category_id, merchant, note,
          account_last4, source, sms_hash, date, raw_sms, created_at,
          available_balance_paise, needs_review
        )
        SELECT
          id,
          CAST(ROUND(amount * 100.0) AS INTEGER),
          NULL,
          type,
          CASE
            WHEN category_id IN (SELECT id FROM $tCategories) THEN category_id
            ELSE NULL
          END,
          merchant,
          note,
          account_last4,
          source,
          sms_hash,
          date,
          raw_sms,
          created_at,
          CASE
            WHEN available_balance IS NOT NULL THEN CAST(ROUND(available_balance * 100.0) AS INTEGER)
            ELSE NULL
          END,
          needs_review
        FROM $tTransactions
      ''');

      await db.execute('DROP TABLE $tTransactions');
      await db.execute('ALTER TABLE transactions_v5 RENAME TO $tTransactions');
      await db.execute(
          'CREATE INDEX idx_transactions_date ON $tTransactions(date DESC)');
      await db.execute(
          'CREATE INDEX idx_transactions_category ON $tTransactions(category_id)');

      // 4. Rebuild udhaari -> udhaari_v5
      await db.execute('''
        CREATE TABLE udhaari_v5 (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          contact_id INTEGER NOT NULL REFERENCES $tContacts(id) ON DELETE CASCADE,
          source_transaction_id INTEGER REFERENCES $tTransactions(id) ON DELETE SET NULL,
          amount_paise INTEGER NOT NULL,
          type TEXT NOT NULL,
          date INTEGER NOT NULL,
          due_date INTEGER,
          note TEXT,
          created_at INTEGER NOT NULL
        )
      ''');

      await db.execute('''
        INSERT INTO udhaari_v5 (
          id, contact_id, source_transaction_id, amount_paise, type, date, due_date, note, created_at
        )
        SELECT
          u.id,
          c.id,
          NULL,
          CAST(ROUND(u.amount * 100.0) AS INTEGER),
          u.type,
          u.date,
          u.due_date,
          u.note,
          u.created_at
        FROM $tUdhaari u
        INNER JOIN $tContacts c
          ON LOWER(c.name) = LOWER(COALESCE(NULLIF(TRIM(u.person_name), ''), 'Unknown'))
      ''');

      await db.execute('DROP TABLE $tUdhaari');
      await db.execute('ALTER TABLE udhaari_v5 RENAME TO $tUdhaari');
      await db.execute(
          'CREATE INDEX idx_udhaari_contact ON $tUdhaari(contact_id)');
      await db.execute(
          'CREATE INDEX idx_udhaari_source_tx ON $tUdhaari(source_transaction_id)');

      // 5. Drop unused legacy table & verify referential integrity
      await db.execute('DROP TABLE IF EXISTS ignored_senders');

      final fkViolations = await db.rawQuery('PRAGMA foreign_key_check;');
      if (fkViolations.isNotEmpty) {
        throw StateError('Foreign key check failed during v5 migration: $fkViolations');
      }
    }
    if (oldVersion < 6) {
      await db.execute(
        'ALTER TABLE $tTransactions ADD COLUMN parser_version INTEGER NOT NULL DEFAULT 1',
      );
      await db.execute(
        'ALTER TABLE $tTransactions ADD COLUMN is_user_locked INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_month_type ON $tTransactions(type, date DESC)',
      );
    }
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      tAppSettings,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      tAppSettings,
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _seedDefaultCategories(Database db) async {
    final batch = db.batch();
    for (final cat in defaultCategories) {
      batch.insert(tCategories, cat.toMap()..remove('id'));
    }
    await batch.commit(noResult: true);
  }

  /// Close (useful for testing)
  Future<void> close() async {
    final db = _database;
    _database = null;
    _initFuture = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
