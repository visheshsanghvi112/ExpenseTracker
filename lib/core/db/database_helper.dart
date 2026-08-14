// lib/core/db/database_helper.dart

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/category_model.dart';

class DatabaseHelper {
  static const _dbName = 'expense_tracker.db';
  static const _dbVersion = 1;

  // Table names
  static const tTransactions = 'transactions';
  static const tCategories = 'categories';
  static const tIgnoredSenders = 'ignored_senders';

  static Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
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
        amount REAL NOT NULL,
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
        is_reimbursable INTEGER NOT NULL DEFAULT 0,
        is_owed_by_friend INTEGER NOT NULL DEFAULT 0,
        available_balance REAL,
        needs_review INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE $tIgnoredSenders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE udhaari (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_name TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        date INTEGER NOT NULL,
        note TEXT,
        is_settled INTEGER NOT NULL DEFAULT 0,
        settled_date INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');

    // Index for fast date-based queries
    await db.execute(
        'CREATE INDEX idx_transactions_date ON $tTransactions(date DESC)');
    await db.execute(
        'CREATE INDEX idx_transactions_category ON $tTransactions(category_id)');

    // Seed default categories
    await _seedDefaultCategories(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future migrations go here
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
    final db = await database;
    await db.close();
    _database = null;
  }
}
