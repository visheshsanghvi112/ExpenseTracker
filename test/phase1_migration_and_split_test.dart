// test/phase1_migration_and_split_test.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:expense_tracker/app.dart';
import 'package:expense_tracker/core/db/contact_dao.dart';
import 'package:expense_tracker/core/db/database_helper.dart';
import 'package:expense_tracker/core/db/transaction_dao.dart';
import 'package:expense_tracker/core/db/udhaari_dao.dart';
import 'package:expense_tracker/core/models/category_model.dart';
import 'package:expense_tracker/core/models/transaction_model.dart';
import 'package:expense_tracker/core/providers/expense_providers.dart';
import 'package:expense_tracker/core/services/sms_parser_service.dart';
import 'package:expense_tracker/core/services/sms_service.dart';
import 'package:expense_tracker/features/transactions/split_expense_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('v4 -> v5 dirty-data migration preserves every row, fixes duplicates/nulls, converts paise, and passes FK check', () async {
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_mig_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final dbPath = p.join(tempDir.path, 'legacy_v4.db');

    // 1. Seed a genuine v4 database with dirty data
    final v4Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE categories (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL UNIQUE,
              icon TEXT NOT NULL,
              color TEXT NOT NULL,
              keywords TEXT NOT NULL DEFAULT ''
            )
          ''');
          await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              amount REAL NOT NULL,
              type TEXT NOT NULL,
              category_id INTEGER,
              merchant TEXT,
              note TEXT,
              account_last4 TEXT,
              source TEXT NOT NULL DEFAULT 'manual',
              sms_hash TEXT UNIQUE,
              date INTEGER NOT NULL,
              raw_sms TEXT,
              is_reimbursable INTEGER NOT NULL DEFAULT 0,
              is_owed_by_friend INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL,
              available_balance REAL,
              needs_review INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE udhaari (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              person_name TEXT,
              phone_number TEXT,
              amount REAL NOT NULL,
              type TEXT NOT NULL,
              date INTEGER NOT NULL,
              due_date INTEGER,
              note TEXT,
              is_settled INTEGER NOT NULL DEFAULT 0,
              settled_date INTEGER,
              created_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE merchant_rules (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              pattern TEXT NOT NULL UNIQUE,
              merchant_name TEXT NOT NULL,
              category_id INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE ignored_senders (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              sender TEXT NOT NULL UNIQUE
            )
          ''');
          await db.execute('''
            CREATE TABLE app_settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
      ),
    );

    final nowMs = DateTime(2026, 5, 10, 14, 30).millisecondsSinceEpoch;
    await v4Db.insert('categories', {
      'id': 1,
      'name': 'Food & Dining',
      'icon': '🍔',
      'color': '#F59E0B',
      'keywords': 'swiggy,zomato',
    });

    // Valid category tx with decimals + balance + dropped legacy columns
    await v4Db.insert('transactions', {
      'id': 10,
      'amount': 333.33,
      'type': 'debit',
      'category_id': 1,
      'merchant': 'Swiggy',
      'note': 'Dinner',
      'account_last4': '4321',
      'source': 'sms',
      'sms_hash': 'hash_10',
      'date': nowMs,
      'raw_sms': 'Rs.333.33 debited',
      'is_reimbursable': 1,
      'is_owed_by_friend': 1,
      'created_at': nowMs,
      'available_balance': 10000.50,
      'needs_review': 0,
    });

    // Orphaned category_id = 9999 + decimal amount
    await v4Db.insert('transactions', {
      'id': 11,
      'amount': 1000.50,
      'type': 'debit',
      'category_id': 9999,
      'merchant': 'BrokenCatMerchant',
      'source': 'manual',
      'date': nowMs + 1000,
      'created_at': nowMs + 1000,
      'needs_review': 0,
    });

    // Mixed-case duplicates ("Rahul" without phone, "rahul" with phone) + null/blank person_name
    await v4Db.insert('udhaari', {
      'id': 1,
      'person_name': 'Rahul',
      'phone_number': null,
      'amount': 250.50,
      'type': 'given',
      'date': nowMs,
      'note': 'Cab',
      'is_settled': 0,
      'created_at': nowMs,
    });
    await v4Db.insert('udhaari', {
      'id': 2,
      'person_name': 'rahul',
      'phone_number': '9876543210',
      'amount': 150.25,
      'type': 'taken',
      'date': nowMs + 2000,
      'note': 'Snacks',
      'is_settled': 1,
      'created_at': nowMs + 500,
    });
    await v4Db.insert('udhaari', {
      'id': 3,
      'person_name': null,
      'phone_number': null,
      'amount': 50.00,
      'type': 'given',
      'date': nowMs + 3000,
      'note': 'Null name row',
      'is_settled': 0,
      'created_at': nowMs + 1000,
    });
    await v4Db.insert('udhaari', {
      'id': 4,
      'person_name': '   ',
      'phone_number': '',
      'amount': 25.75,
      'type': 'given',
      'date': nowMs + 4000,
      'note': 'Blank name row',
      'is_settled': 0,
      'created_at': nowMs + 1500,
    });

    await v4Db.insert('ignored_senders', {'sender': 'PROMOSMS'});
    await v4Db.insert('app_settings', {'key': 'monthly_budget', 'value': '50000'});
    await v4Db.close();

    // 2. Open with v5 DatabaseHelper to trigger onUpgrade v4 -> v5
    final helper = DatabaseHelper(dbPathOverride: dbPath);
    final db = await helper.database;
    addTearDown(() async => db.close());

    // Verify PRAGMA foreign_keys = ON and zero FK violations
    final fkStatus = await db.rawQuery('PRAGMA foreign_keys');
    expect(fkStatus.first.values.first, 1);
    final fkCheck = await db.rawQuery('PRAGMA foreign_key_check');
    expect(fkCheck, isEmpty);

    // Dead table dropped; app_settings preserved
    final ignoredTable = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='ignored_senders'",
    );
    expect(ignoredTable, isEmpty);
    expect(await helper.getSetting('monthly_budget'), '50000');

    // Verify transactions rebuilt cleanly with paise & sanitized category_id
    final txRows = await db.query('transactions', orderBy: 'id ASC');
    expect(txRows.length, 2);
    expect(txRows[0]['id'], 10);
    expect(txRows[0]['amount_paise'], 33333);
    expect(txRows[0]['available_balance_paise'], 1000050);
    expect(txRows[0]['category_id'], 1);
    expect(txRows[0].containsKey('is_reimbursable'), isFalse);

    expect(txRows[1]['id'], 11);
    expect(txRows[1]['amount_paise'], 100050);
    expect(txRows[1]['category_id'], isNull); // orphaned 9999 sanitized

    // Verify contacts normalized & deduplicated while preserving phone number
    final contactDao = ContactDao(helper);
    final contacts = await contactDao.getAll();
    expect(contacts.length, 2);

    final rahulContact = contacts.firstWhere((c) => c.name.toLowerCase() == 'rahul');
    expect(rahulContact.phone, '9876543210');

    final unknownContact = contacts.firstWhere((c) => c.name == 'Unknown');

    // Verify ZERO udhaari row loss & exact paise values
    final udhaariDao = UdhaariDao(helper);
    final udhaariRows = await udhaariDao.getAll();
    expect(udhaariRows.length, 4);

    final row1 = udhaariRows.firstWhere((u) => u.id == 1);
    final row2 = udhaariRows.firstWhere((u) => u.id == 2);
    final row3 = udhaariRows.firstWhere((u) => u.id == 3);
    final row4 = udhaariRows.firstWhere((u) => u.id == 4);

    expect(row1.amountPaise, 25050);
    expect(row1.contactId, rahulContact.id);
    expect(row2.amountPaise, 15025);
    expect(row2.contactId, rahulContact.id);
    expect(row3.amountPaise, 5000);
    expect(row3.contactId, unknownContact.id);
    expect(row4.amountPaise, 2575);
    expect(row4.contactId, unknownContact.id);
  });

  test('SplitMath distributes remainder paise deterministically and validates custom splits', () {
    final threeWay1000 = SplitMath.splitEquallyPaise(100000, 3);
    expect(threeWay1000, [33334, 33333, 33333]);
    expect(threeWay1000.fold<int>(0, (a, b) => a + b), 100000);

    final threeWay100 = SplitMath.splitEquallyPaise(10000, 3);
    expect(threeWay100, [3334, 3333, 3333]);
    expect(threeWay100.fold<int>(0, (a, b) => a + b), 10000);

    expect(() => SplitMath.splitEquallyPaise(1000, 0), throwsArgumentError);
    expect(() => SplitMath.splitEquallyPaise(-10, 2), throwsArgumentError);

    final myShare = SplitMath.validateCustomSplits(
      totalPaise: 120000,
      participantSplitsPaise: [40000, 30000],
    );
    expect(myShare, 50000);

    expect(
      () => SplitMath.validateCustomSplits(
        totalPaise: 10000,
        participantSplitsPaise: [6000, 5000],
      ),
      throwsArgumentError,
    );
  });

  test('Split DB persistence updates monthly personal spend, replaces edits atomically, and enforces FKs', () async {
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_split_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final dbPath = p.join(tempDir.path, 'split_v5.db');
    final helper = DatabaseHelper(dbPathOverride: dbPath);
    final db = await helper.database;
    addTearDown(() async => db.close());

    final txDao = TransactionDao(helper);
    final udhaariDao = UdhaariDao(helper);
    final contactDao = ContactDao(helper);

    final now = DateTime.now();
    final txId = await txDao.insert(TransactionModel(
      amountPaise: 120000, // Paid ₹1,200
      type: TransactionType.debit,
      merchant: 'Family Dinner',
      source: TransactionSource.manual,
      date: now,
      createdAt: now,
    ));
    expect(txId, greaterThan(0));

    // Before split, full ₹1,200 counts toward monthly debit
    expect(await txDao.getTotalDebitForMonth(now.year, now.month), 1200.0);

    final insertedTx = (await txDao.getAll()).firstWhere((t) => t.id == txId);

    // Equal 3-way split: Me (₹400), Arjun (₹400), Rohan (₹400)
    await txDao.saveSplit(
      transaction: insertedTx,
      mySharePaise: 40000,
      splits: const [
        SplitAllocationInput(personName: 'Arjun', amountPaise: 40000),
        SplitAllocationInput(personName: 'Rohan', amountPaise: 40000),
      ],
      splitNote: 'Split: Family Dinner',
    );

    // Monthly personal spend must drop to ₹400!
    expect(await txDao.getTotalDebitForMonth(now.year, now.month), 400.0);
    final linkedAfterSave = await udhaariDao.getBySourceTransactionId(txId);
    expect(linkedAfterSave.length, 2);
    expect(await udhaariDao.getLinkedSplitSumPaise(txId), 80000);

    // Editing the split atomically replaces old rows cleanly (no duplicate udhaari rows)
    final splitTx = (await txDao.getAll()).firstWhere((t) => t.id == txId);
    await txDao.saveSplit(
      transaction: splitTx,
      mySharePaise: 50000,
      splits: const [
        SplitAllocationInput(personName: 'Arjun', amountPaise: 70000),
      ],
      splitNote: 'Split: Family Dinner (Custom)',
    );

    expect(await txDao.getTotalDebitForMonth(now.year, now.month), 500.0);
    final linkedAfterEdit = await udhaariDao.getBySourceTransactionId(txId);
    expect(linkedAfterEdit.length, 1);
    expect(linkedAfterEdit.first.personName, 'Arjun');
    expect(linkedAfterEdit.first.amountPaise, 70000);

    // Deleting the parent transaction must preserve Khata ledger entry with ON DELETE SET NULL
    await txDao.delete(txId);
    final arjunEntries = await udhaariDao.getByPerson('Arjun');
    expect(arjunEntries.length, 1);
    expect(arjunEntries.first.sourceTransactionId, isNull);

    // Deleting Arjun contact must cascade delete his udhaari entries (ON DELETE CASCADE)
    final arjunContact = await contactDao.getByName('Arjun');
    expect(arjunContact, isNotNull);
    await contactDao.delete(arjunContact!.id!);
    expect(await udhaariDao.getByPerson('Arjun'), isEmpty);
  });

  test('SmsService.exportAllSmsJson streams all SMS including missing fields into valid JSON', () async {
    const channel = MethodChannel('com.expensetracker/sms_native');
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_dump_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'getSmsCount') return 3;
      if (call.method == 'getSmsBatch') {
        final afterId = (call.arguments as Map)['afterId'] as int;
        if (afterId >= 3) return {'items': [], 'lastId': 3, 'hasMore': false};
        return {
          'items': [
            {
              'id': 1,
              'address': 'HDFCBK',
              'body': 'Rs.450.00 debited from A/c **4321 at Swiggy on 10-12-26. Ref: RRN123',
              'date': DateTime(2026, 12, 10, 12, 0).millisecondsSinceEpoch,
            },
            {
              'id': 2,
              'address': 'JIOINF',
              'body': 'Your OTP is 987654 for login.',
              'date': 0, // missing date
            },
            {
              'id': 3,
              'address': '',
              'body': '', // empty body
              'date': 0,
            },
          ],
          'lastId': 3,
          'hasMore': false,
        };
      }
      if (call.method == 'saveExportToDownloads') {
        return {'uri': 'content://downloads/test', 'displayPath': 'Downloads/SpendTrace/test.json'};
      }
      return null;
    });

    final service = SmsService(isSmsSupportedOverride: true);
    final result = await service.exportAllSmsJson(
      categories: defaultCategories,
      outputDirOverride: tempDir,
    );

    expect(result.totalSms, 3);
    expect(result.parsedFinancialCount, 1);
    expect(result.unparsedCount, 2);
    expect(result.downloadsDisplayPath, 'Downloads/SpendTrace/test.json');

    final decoded = jsonDecode(await File(result.cacheFilePath).readAsString()) as Map<String, dynamic>;
    final messages = decoded['messages'] as List<dynamic>;
    expect(messages.length, 3);
    expect((messages[0] as Map)['parsed']['merchant'], 'Swiggy');
    expect((messages[1] as Map)['date_iso'], isNull);
    expect((messages[2] as Map)['parsed'], isNull);
  });

  testWidgets('Bottom navigation switches freely across all tabs and back to Home without freezing', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ExpenseTrackerApp(),
      ),
    );
    await tester.pump();

    expect(find.text('SpendTrace'), findsWidgets);

    // Go to Khatabook (index 2)
    await tester.tap(find.text('Khatabook'));
    await tester.pumpAndSettle();
    expect(find.text('Khata Book'), findsOneWidget);

    // Go to Summary (index 3)
    await tester.tap(find.text('Summary'));
    await tester.pumpAndSettle();

    // Switch back to lower-index Home (index 0) and Transactions (index 1)
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('SpendTrace').hitTestable(), findsWidgets);

    await tester.tap(find.text('Transactions'));
    await tester.pumpAndSettle();
    expect(find.text('Transactions Log').hitTestable(), findsOneWidget);
  });

  test('Lazy rawSms loading preserves raw_sms on light updates and reconcileFullSmsRescan prunes unlocked spam only', () async {
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_rescan_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final helper = DatabaseHelper(dbPathOverride: p.join(tempDir.path, 'v6_test.db'));
    final db = await helper.database;
    addTearDown(() async => db.close());

    final txDao = TransactionDao(helper);
    final now = DateTime(2026, 12, 11, 10, 0);

    // 1. Unlocked spam SMS (older parser v1) -> should be pruned on full rescan
    await txDao.insert(TransactionModel(
      amountPaise: 500000,
      type: TransactionType.credit,
      merchant: 'Spam Offer',
      source: TransactionSource.sms,
      smsHash: 'spam_hash_1',
      rawSms: 'Pre-approved loan Rs.5000',
      date: now,
      createdAt: now,
      parserVersion: 1,
      isUserLocked: false,
    ));

    // 2. Unlocked real SMS -> should keep raw_sms during light getAll + update, and update on rescan
    final unlockedRealId = await txDao.insert(TransactionModel(
      amountPaise: 25000,
      type: TransactionType.debit,
      merchant: 'Old Merchant',
      source: TransactionSource.sms,
      smsHash: 'real_hash_1',
      rawSms: 'Rs.250.00 debited at Swiggy',
      date: now,
      createdAt: now,
      parserVersion: 1,
      isUserLocked: false,
    ));

    // 3. User-locked SMS -> must NEVER be pruned or overwritten on rescan
    await txDao.insert(TransactionModel(
      amountPaise: 10000,
      type: TransactionType.debit,
      merchant: 'User Named Tea',
      source: TransactionSource.sms,
      smsHash: 'locked_hash_1',
      rawSms: 'UPI Rs.100',
      date: now,
      createdAt: now,
      parserVersion: 1,
      isUserLocked: true,
    ));

    // Light list omits raw_sms; getRawSmsById loads it lazily; light update preserves raw_sms
    final lightList = await txDao.getAll(includeRawSms: false);
    final unlockedLight = lightList.firstWhere((t) => t.id == unlockedRealId);
    expect(unlockedLight.rawSms, isNull);
    expect(await txDao.getRawSmsById(unlockedRealId), 'Rs.250.00 debited at Swiggy');

    await txDao.update(unlockedLight.copyWith(note: 'Test note'));
    expect(await txDao.getRawSmsById(unlockedRealId), 'Rs.250.00 debited at Swiggy');

    // Reconcile full rescan: only real_hash_1 + new_hash_2 come back
    final rescan = await txDao.reconcileFullSmsRescan([
      TransactionModel(
        amountPaise: 25000,
        type: TransactionType.debit,
        merchant: 'Swiggy',
        source: TransactionSource.sms,
        smsHash: 'real_hash_1',
        rawSms: 'Rs.250.00 debited at Swiggy',
        date: now,
        createdAt: now,
        parserVersion: 2,
      ),
      TransactionModel(
        amountPaise: 40000,
        type: TransactionType.debit,
        merchant: 'Uber',
        source: TransactionSource.sms,
        smsHash: 'new_hash_2',
        rawSms: 'Rs.400.00 paid to Uber',
        date: now,
        createdAt: now,
        parserVersion: 2,
      ),
    ]);

    expect(rescan.pruned, 1); // spam_hash_1 removed
    expect(rescan.updated, 1); // real_hash_1 updated to Swiggy
    expect(rescan.added, 1); // new_hash_2 inserted

    final after = await txDao.getAll();
    expect(after.any((t) => t.smsHash == 'spam_hash_1'), isFalse);
    expect(after.firstWhere((t) => t.smsHash == 'real_hash_1').merchant, 'Swiggy');
    expect(after.firstWhere((t) => t.smsHash == 'locked_hash_1').merchant, 'User Named Tea');

    final sqlSummary = await txDao.getMonthlySummarySql(now.year, now.month);
    expect(sqlSummary.totalDebit, 750.0); // 250 + 100 + 400
    expect(sqlSummary.totalCredit, 0.0);
  });

  test('SmsParserService blocks official bank-header promo/EMI/statement spam while keeping real txns', () {
    final parser = SmsParserService();
    final dt = DateTime(2026, 12, 10, 12, 0);

    final spamSamples = [
      'HDFC Bank: Upgrade your Credit Card limit up to Rs.5,00,000 today! Click here.',
      'ICICI Bank: Convert your purchases of Rs.12,000 into Easy EMI starting at Rs.999/mo.',
      'AXIS BANK: Your Credit Card e-statement for Dec 2026 is ready. Min Amt Due Rs.1,200.',
      'SBI: Rs.3,500 will be auto-debited on 15-12-26 for SIP.',
      'KOTAKB: Instant personal loan of Rs.2,00,000 approved for you! Apply now.',
    ];

    for (final sms in spamSamples) {
      final res = parser.parse(sms, sender: 'AD-HDFCBK', smsDate: dt);
      expect(res.isFinancial, isFalse, reason: 'Should reject spam SMS: $sms');
    }

    final real = parser.parse(
      'Rs.450.00 debited from A/c **4321 to VPA swiggy@axisbank on 10-12-26. Ref 634512349012',
      sender: 'AD-HDFCBK',
      smsDate: dt,
    );
    expect(real.isFinancial, isTrue);
    expect(real.type, TransactionType.debit);
    expect(real.amount, 450.0);
  });

  test('Editing/deleting split-linked udhaari rows keeps parent my_share_paise consistent & sinceDate scopes rescan', () async {
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_sync_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final helper = DatabaseHelper(dbPathOverride: p.join(tempDir.path, 'integrity.db'));
    final db = await helper.database;
    addTearDown(() async => db.close());

    final txDao = TransactionDao(helper);
    final udhaariDao = UdhaariDao(helper);

    final oldDate = DateTime(2026, 10, 1);
    final newDate = DateTime(2026, 12, 5);

    await txDao.insert(TransactionModel(
      amountPaise: 99900,
      type: TransactionType.debit,
      merchant: 'Old Oct Expense',
      source: TransactionSource.sms,
      smsHash: 'oct_old_hash',
      date: oldDate,
      createdAt: oldDate,
    ));

    final dinnerId = await txDao.insert(TransactionModel(
      amountPaise: 120000,
      type: TransactionType.debit,
      merchant: 'Dinner',
      source: TransactionSource.manual,
      date: newDate,
      createdAt: newDate,
    ));
    final dinnerTx = (await txDao.getById(dinnerId))!;

    await txDao.saveSplit(
      transaction: dinnerTx,
      mySharePaise: 40000,
      splits: const [
        SplitAllocationInput(personName: 'Brother1', amountPaise: 40000),
        SplitAllocationInput(personName: 'Brother2', amountPaise: 40000),
      ],
    );

    final linked = await udhaariDao.getBySourceTransactionId(dinnerId);
    expect(linked.length, 2);

    // Updating Brother1 from ₹400 -> ₹500 must reduce mySharePaise from ₹400 -> ₹300
    await udhaariDao.update(linked[0].copyWith(amountPaise: 50000));
    expect((await txDao.getById(dinnerId))!.mySharePaise, 30000);

    // Editing Brother1 to ₹900 (total ₹900 + ₹400 = ₹1300 > ₹1200) must reject cleanly
    await expectLater(
      udhaariDao.update(linked[0].copyWith(amountPaise: 90000)),
      throwsArgumentError,
    );
    expect((await txDao.getById(dinnerId))!.mySharePaise, 30000);

    // Deleting Brother1 must recompute mySharePaise to ₹800 (1200 - 400)
    await udhaariDao.delete(linked[0].id!);
    expect((await txDao.getById(dinnerId))!.mySharePaise, 80000);

    // Deleting Brother2 contact cascades and resets mySharePaise to null
    await udhaariDao.deletePerson('Brother2');
    expect((await txDao.getById(dinnerId))!.mySharePaise, isNull);

    // reconcileFullSmsRescan with sinceDate must NOT delete oct_old_hash before sinceDate
    await txDao.reconcileFullSmsRescan(const [], sinceDate: DateTime(2026, 12, 1));
    expect((await txDao.getAll()).any((t) => t.smsHash == 'oct_old_hash'), isTrue);
  });

  test('Parser handles real Indian bank patterns, rejects OTP/scam/freebie/refund spam, and deduplicates merchant echoes', () async {
    final parser = SmsParserService();
    final dt = DateTime(2026, 10, 8, 12, 0);

    final mustReject = [
      ('JK-BOBOTP-S', '391452 is OTP for payment of INR 115790.0 to radicalforms via bob World Internet. RefNo-493250578. DO NOT disclose OTP to anyone.'),
      ('JM-RZRPAY', 'VISHESH has requested payment of INR 50000.00. You can pay through this link: https://rzp.io/rzp/test - Razorpay'),
      ('AX-iPaytm-S', 'Congratulations! Automatic payment of Rs.139 for Apple Media Services has been setup successfully - Paytm'),
      ('AX-iPaytm', 'Merchant has requested payment of Rs 120.75. Click https://paytm.me/iPaytm/test to pay using Paytm/UPI app :Paytm'),
      ('AX-ALTOSS-S', 'Dear Sir/Mam, Salary of Rs 39800 is generated for your Simple Working in spare time by api.whatsapp.com/send?phone=123 ALTOS'),
      ('AX-KDHOSP-S', 'LABCRITICALALERTS: Dear Student, A/C 123456 sep 6 10:44 Class credited! Ref. R892134 Recd Rs.6631 Count Bal:Rs.52371 Withdraw now: bit.ly/test'),
      ('JM-YESBNK-S', 'You have received a UPI-Mandate collect request from SPOTIFY INDIA PVT LTD for Rs. 199.00. Login into SUPERMONEY application to authorize.'),
      ('JX-ZEPTON', 'Dear customer, Rs. 125 free cash is credited to your Zepto wallet - Use it for extra savings'),
      ('TG-SMYTTN', 'Update: 4 FREEBIES (Worth Rs.500+) has been credited to your Smytten Account. Applicable till 11:59pm.'),
      ('JM-blnkit-S', 'We have initiated a refund of Rs.105.00 for ORD12345 to your original payment mode, which should reflect in 4-7 business days. -blinkit'),
      ('JM-AJIOIN-S', 'Hi! Refund of Rs. 250 has been initiated & will reflect in 5-7 business days in your source account.'),
      ('AX-EPFOHO-S', 'Dear XXXXXXXX7238, your passbook balance against MHBAN0010 is Rs. 16,450/-. Contribution of Rs. 2,350/- for due month May-26 has been received.'),
    ];

    for (final (sender, body) in mustReject) {
      final res = parser.parse(body, sender: sender, smsDate: dt);
      expect(res.isFinancial, isFalse, reason: 'Expected rejection for $sender: $body');
    }

    // Recovered BOBTXN "transferred from" format
    final bobTransfer = parser.parse(
      'Rs.233 transferred from A/c ...7059 to:UPI/515469838412. Total Bal:Rs.7212.62CR. Avlbl Amt:Rs.7212.62(03-06-2025 17:58:05) - Bank of Baroda',
      sender: 'VD-BOBTXN-S',
      smsDate: dt,
    );
    expect(bobTransfer.isFinancial, isTrue);
    expect(bobTransfer.type, TransactionType.debit);
    expect(bobTransfer.amount, 233.0);
    expect(bobTransfer.accountLast4, '7059');

    // Historical BOBSMS "credited to <vpa> UPI Ref:" extracts merchant cleanly
    final bobLegacyVpa = parser.parse(
      'Rs 40.00 debited from A/C XXXXXX7059 and credited to q048265836@ybl UPI Ref:284488971469. Not you? Call 18005700 -BOB',
      sender: 'JM-BOBSMS-S',
      smsDate: dt,
    );
    expect(bobLegacyVpa.isFinancial, isTrue);
    expect(bobLegacyVpa.merchant, 'PhonePe Merchant (QR)');
    expect(bobLegacyVpa.needsReview, isFalse);

    // PayU & Easebuzz payment confirmations accepted cleanly
    final payu = parser.parse(
      'Transaction No. 27972739046 for Rs. 114.00 done for Hardcastle Restaurants Pvt Ltd has succeeded Team PayU',
      sender: 'JD-PAYUIB-S',
      smsDate: dt,
    );
    expect(payu.isFinancial, isTrue);
    expect(payu.type, TransactionType.debit);
    expect(payu.amount, 114.0);
    expect(payu.merchant, 'Hardcastle Restaurants Pvt Ltd');

    final easebuzz = parser.parse(
      'Dear Customer, Thank you for making a successful transaction. Your transaction with TXN ID - E2510140NQ7CA5 has been successfully processed. Amount deducted is Rs. 880.0 -Easebuzz',
      sender: 'CP-EASEBZ-S',
      smsDate: dt,
    );
    expect(easebuzz.isFinancial, isTrue);
    expect(easebuzz.type, TransactionType.debit);
    expect(easebuzz.amount, 880.0);

    // Correlator deduplicates Swiggy merchant echo when matching bank debit exists within 5 mins
    const channel = MethodChannel('com.expensetracker/sms_native');
    final swiggyDt = DateTime(2026, 7, 11, 1, 7, 10);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'getSmsCount') return 2;
      if (call.method == 'getSmsBatch') {
        return {
          'items': [
            {
              'id': 1,
              'address': 'JD-SWIGGY-S',
              'body': 'Payment Confirmed! Your Swiggy Order #242678144054110 of Rs. 52.0 was successfully paid on 11/07/2026 at 01:07 AM. Txn ID: 266787446000087. Enjoy your order!',
              'date': swiggyDt.millisecondsSinceEpoch,
            },
            {
              'id': 2,
              'address': 'JK-BOBSMS-S',
              'body': 'Rs.52.00 Dr. from A/C XXXXXX7059 and Cr. to upiswiggy@icici. Ref:655890303313. AvlBal:Rs58925.08(2026:07:11 01:07:34). Not you? Call 18005700/5000-BOB',
              'date': swiggyDt.add(const Duration(seconds: 24)).millisecondsSinceEpoch,
            },
          ],
          'lastId': 2,
          'hasMore': false,
        };
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = SmsService(isSmsSupportedOverride: true);
    final results = await service.readAndParseAll(categories: defaultCategories);
    expect(results.length, 1);
    expect(results.first.accountLast4, '7059');
  });

  test('Micro-NLP classifier gates -P promo DLT & URL spam, and flags unseen templates for review', () {
    final parser = SmsParserService();
    final dt = DateTime(2026, 12, 11, 14, 0);

    // 1. DLT -P promo header without bank ledger proof -> rejected
    final promoDlt = parser.parse(
      'Rs. 500 credited to your shopping wallet! Use code FEST50 on your next order.',
      sender: 'CP-SHOPPR-P',
      smsDate: dt,
    );
    expect(promoDlt.isFinancial, isFalse);

    // 2. Unseen domain/URL + reward/withdraw CTA without bank proof -> rejected
    final urlScam = parser.parse(
      'Rs. 4,500 received in your account! Tap https://go3.in/claim to verify and withdraw.',
      sender: 'AX-UNKNWN-S',
      smsDate: dt,
    );
    expect(urlScam.isFinancial, isFalse);

    // 3. Unseen legit-sounding wallet alert without ref/account -> accepted with needsReview = true
    final unseenWallet = parser.parse(
      'INR 320.00 spent at FreshBrew via NewPay Wallet on 11-12-2026.',
      sender: 'JX-NEWWAL-S',
      smsDate: dt,
    );
    expect(unseenWallet.isFinancial, isTrue);
    expect(unseenWallet.type, TransactionType.debit);
    expect(unseenWallet.amount, 320.0);
    expect(unseenWallet.needsReview, isTrue);
  });

  test('markTransactionAsSpam persists ignore rules and blocks re-import across scans', () async {
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_spam_ignore_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final helper = DatabaseHelper(dbPathOverride: p.join(tempDir.path, 'spam_ignore.db'));
    final db = await helper.database;
    addTearDown(() async => db.close());

    final smsService = SmsService(isSmsSupportedOverride: true);
    final container = ProviderContainer(
      overrides: [
        dbHelperProvider.overrideWithValue(helper),
        smsServiceProvider.overrideWithValue(smsService),
      ],
    );
    addTearDown(container.dispose);

    await container.read(appBootstrapProvider.future);
    final dao = container.read(transactionDaoProvider);

    const falseBody =
        'Dear Customer, INR 1,999.00 debited via EasyClub membership. Details bit.ly/easyclub123 -EasyClub';
    final parsedFalse = SmsParserService().parse(
      falseBody,
      sender: 'AX-EASYCB-S',
      smsDate: DateTime(2026, 12, 11, 10, 0),
    );

    final id = await dao.insert(
      TransactionModel(
        amount: 1999.0,
        type: TransactionType.debit,
        merchant: 'EasyClub',
        source: TransactionSource.sms,
        smsHash: parsedFalse.hash,
        date: DateTime(2026, 12, 11, 10, 0),
        rawSms: falseBody,
        createdAt: DateTime.now(),
        needsReview: true,
      ),
    );
    final siblingSpamId = await dao.insert(
      TransactionModel(
        amount: 2499.0,
        type: TransactionType.debit,
        merchant: 'EasyClub',
        source: TransactionSource.sms,
        smsHash: 'sibling_easyclub_hash',
        date: DateTime(2026, 12, 11, 10, 5),
        rawSms: 'Another spam INR 2499 debited bit.ly/easyclub456',
        createdAt: DateTime.now(),
      ),
    );
    final lockedId = await dao.insert(
      TransactionModel(
        amount: 500.0,
        type: TransactionType.debit,
        merchant: 'Verified bit.ly Merch',
        source: TransactionSource.sms,
        smsHash: 'locked_hash',
        date: DateTime(2026, 12, 11, 10, 10),
        rawSms: 'User kept bit.ly receipt',
        createdAt: DateTime.now(),
        isUserLocked: true,
      ),
    );
    await container.read(transactionsProvider.notifier).loadTransactions();
    final insertedTx = container.read(transactionsProvider).firstWhere((t) => t.id == id);

    // Safe spam pattern extraction identifies bit.ly host & never blocks bank tokens
    final extractedPattern = SmsService.extractSpamPatternFromRawSms(falseBody);
    expect(extractedPattern, 'bit.ly');
    expect(
      SmsService.extractSpamPatternFromRawSms('Rs.100 debited from A/C XX7059 -BOB'),
      isNull,
    );
    expect(
      SmsService.extractSpamPatternFromRawSms('Rs.500 debited on 12-Oct-2026'),
      isNull,
    );
    expect(SmsService.extractSenderFamily('AX-ALTOSS-S'), 'altoss');

    // Mark as spam -> deletes row + unlocked matching siblings while keeping user-locked rows
    final blockedPat = await container.read(transactionsProvider.notifier).markTransactionAsSpam(
          insertedTx,
          blockSimilar: true,
          customPattern: extractedPattern,
        );
    expect(blockedPat, 'bit.ly');
    final remaining = container.read(transactionsProvider);
    expect(remaining.where((t) => t.id == id), isEmpty);
    expect(remaining.where((t) => t.id == siblingSpamId), isEmpty);
    expect(remaining.where((t) => t.id == lockedId), hasLength(1));

    final ignoredState = container.read(ignoredSmsProvider);
    expect(ignoredState.hashes.contains(parsedFalse.hash), isTrue);
    expect(ignoredState.patterns.contains('bit.ly'), isTrue);

    // Mock Android SMS inbox returning the same false SMS + a new variant from bit.ly + a genuine BOB SMS
    const channel = MethodChannel('com.expensetracker/sms_native');
    final nowDt = DateTime(2026, 12, 11, 11, 0);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'getSmsCount') return 3;
      if (call.method == 'getSmsBatch') {
        return {
          'items': [
            {
              'id': 1,
              'address': 'AX-EASYCB-S',
              'body': falseBody,
              'date': nowDt.millisecondsSinceEpoch,
            },
            {
              'id': 2,
              'address': 'VM-EASYCB-S',
              'body': 'INR 2500.00 debited for VIP offer bit.ly/easyclub999 -EasyClub',
              'date': nowDt.add(const Duration(minutes: 1)).millisecondsSinceEpoch,
            },
            {
              'id': 3,
              'address': 'JX-BOBSMS-S',
              'body': 'Rs.120.00 Dr. from A/C XXXXXX7059 and Cr. to zomato@hdfcbank. Ref:655890303399. AvlBal:Rs50000.00(2026:12:11 11:02:00). Not you? Call 18005700/5000-BOB',
              'date': nowDt.add(const Duration(minutes: 2)).millisecondsSinceEpoch,
            },
          ],
          'lastId': 3,
          'hasMore': false,
        };
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final rescanned = await smsService.readAndParseAll(
      categories: defaultCategories,
      ignoredSenders: ignoredState.senders,
      ignoredHashes: ignoredState.hashes,
      ignoredPatterns: ignoredState.patterns,
    );
    expect(rescanned.length, 1);
    expect(rescanned.first.amount, 120.0);
    expect(rescanned.first.accountLast4, '7059');
  });
}
