// test/widget_test.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:expense_tracker/app.dart';
import 'package:expense_tracker/core/db/category_dao.dart';
import 'package:expense_tracker/core/db/database_helper.dart';
import 'package:expense_tracker/core/db/transaction_dao.dart';
import 'package:expense_tracker/core/db/udhaari_dao.dart';
import 'package:expense_tracker/core/models/category_model.dart';
import 'package:expense_tracker/core/models/udhaari_model.dart';
import 'package:expense_tracker/core/providers/expense_providers.dart';
import 'package:expense_tracker/core/services/sms_parser_service.dart';
import 'package:expense_tracker/core/services/sms_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('App loads smoke test with clean dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ExpenseTrackerApp(),
      ),
    );
    await tester.pump();

    expect(find.text('SpendTrace'), findsWidgets);
    expect(find.text('Import Expenses from SMS'), findsOneWidget);
    expect(find.text('Allow & Scan SMS'), findsOneWidget);
    expect(find.text('Manual Only'), findsOneWidget);
  });

  test('trackingStartDateProvider defaults to null so all SMS are scanned', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(trackingStartDateProvider), isNull);
  });

  test('SmsService fetches all batches without truncation', () async {
    const channel = MethodChannel('com.expensetracker/sms_native');
    final calls = <String>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call.method);
      if (call.method == 'getSmsCount') {
        return 2;
      }
      if (call.method == 'getSmsBatch') {
        final afterId = (call.arguments as Map)['afterId'] as int;
        if (afterId == -1) {
          return {
            'items': [
              {
                'address': 'HDFCBK',
                'body': 'Rs.250.00 debited from A/c **4321 at Swiggy on 10-Aug-26.',
                'date': DateTime(2026, 8, 10, 12, 0).millisecondsSinceEpoch,
              },
            ],
            'lastId': 10,
            'hasMore': true,
          };
        }
        return {
          'items': [
            {
              'address': 'SBIINB',
              'body': 'Rs.500.00 debited from A/c **9999 at Amazon on 11-Aug-26.',
              'date': DateTime(2026, 8, 11, 12, 0).millisecondsSinceEpoch,
            },
          ],
          'lastId': 20,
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
    final txs = await service.readAndParseAll(categories: defaultCategories);

    expect(calls, ['getSmsCount', 'getSmsBatch', 'getSmsBatch']);
    expect(txs.length, 2);
    expect(txs.map((t) => t.amount), containsAll([500.0, 250.0]));
  });

  test('SmsParserService.matchCategory matches default & custom categories and falls back to Other', () {
    final parser = SmsParserService();
    final categories = [
      ...defaultCategories,
      const CategoryModel(
        id: 99,
        name: 'Pets',
        icon: '🐾',
        color: '#42A5F5',
        keywords: ['vet clinic', 'petco'],
      ),
    ];

    expect(parser.matchCategory('Paid Rs.1500 for Mutual Fund SIP via Groww', 'Groww', categories), 11);
    expect(parser.matchCategory('Paid Rs.599 for Netflix subscription', 'Netflix', categories), 9);
    expect(parser.matchCategory('Paid Rs.799 for Jio broadband bill', 'Jio', categories), 8);
    expect(parser.matchCategory('Paid Rs.420 at Apollo Pharmacy', 'Apollo', categories), 10);
    expect(parser.matchCategory('Paid Rs.800 at Vet Clinic', 'Vet Clinic', categories), 99);
    expect(parser.matchCategory('Paid Rs.100 at Unknown Shop', 'Unknown Shop', categories), 12);
  });

  test('SmsParserService.extractDate preserves smsDate time on same day and rejects invalid day', () {
    final parser = SmsParserService();
    final smsTimestamp = DateTime(2026, 8, 10, 14, 35, 22);

    final sameDay = parser.extractDate('Debited on 10-Aug-26 via UPI', smsDate: smsTimestamp);
    expect(sameDay, DateTime(2026, 8, 10, 14, 35, 22));

    final invalidDay = parser.extractDate('Debited on 00/08/26 via UPI');
    expect(invalidDay, isNull);
  });

  test('DatabaseHelper app_settings and CategoryDao.update work without duplicating rows', () async {
    final dbHelper = DatabaseHelper();
    await dbHelper.setSetting('monthly_budget', '45000');
    expect(await dbHelper.getSetting('monthly_budget'), '45000');

    final dao = CategoryDao(dbHelper);
    final before = await dao.getAll();
    final first = before.first;
    await dao.update(first.copyWith(keywords: [...first.keywords, 'customkw']));
    final after = await dao.getAll();

    expect(after.length, before.length);
    expect(after.firstWhere((c) => c.id == first.id).keywords, contains('customkw'));
  });

  test('High-volume scale test: streams 15,000 SMS across batches and bulk-inserts cleanly', () async {
    const channel = MethodChannel('com.expensetracker/sms_native');
    const totalSms = 15000;
    const batchSize = 1500;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'getSmsCount') {
        return totalSms;
      }
      if (call.method == 'getSmsBatch') {
        final afterId = (call.arguments as Map)['afterId'] as int;
        final start = afterId < 0 ? 0 : afterId;
        final end = (start + batchSize) > totalSms ? totalSms : start + batchSize;
        final items = <Map<String, dynamic>>[];

        for (int i = start; i < end; i++) {
          final isFinancial = i % 10 == 0; // 1,500 financial SMS + 13,500 OTP/promo SMS
          final dt = DateTime(2025, 1, 1).add(Duration(minutes: i));
          items.add({
            'address': isFinancial ? 'HDFCBK' : 'JIOINF',
            'body': isFinancial
                ? 'Rs.${100 + (i % 500)}.00 debited from A/c **4321 at Swiggy on ${dt.day.toString().padLeft(2, '0')}-01-25. Ref: REF$i'
                : 'Your OTP is ${100000 + (i % 900000)} for login.',
            'date': dt.millisecondsSinceEpoch,
          });
        }

        return {
          'items': items,
          'lastId': end,
          'hasMore': end < totalSms,
        };
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = SmsService(isSmsSupportedOverride: true);
    final txs = await service.readAndParseAll(categories: defaultCategories);

    expect(txs.length, 1500);
    expect(service.lastScannedMaxTimestampMs, isNotNull);

    final dbHelper = DatabaseHelper();
    final txDao = TransactionDao(dbHelper);
    await txDao.deleteAll();
    final inserted = await txDao.insertAll(txs);
    expect(inserted, 1500);

    // Second insert of same batch must deduplicate 100% cleanly
    final duplicateInserted = await txDao.insertAll(txs);
    expect(duplicateInserted, 0);
  });

  test('Khatabook merges case-insensitive names and updates contact across entries', () async {
    final dbHelper = DatabaseHelper();
    final dao = UdhaariDao(dbHelper);
    await dao.deleteAll();

    await dao.insert(UdhaariModel(
      personName: 'Rahul',
      amount: 500,
      type: UdhaariType.given,
      date: DateTime(2026, 8, 1),
      createdAt: DateTime.now(),
    ));
    await dao.insert(UdhaariModel(
      personName: 'rahul',
      amount: 200,
      type: UdhaariType.taken,
      date: DateTime(2026, 8, 2),
      createdAt: DateTime.now(),
    ));

    await dao.updatePersonContact('Rahul', 'Rahul Sharma', '9876543210');
    final rows = await dao.getByPerson('Rahul Sharma');
    expect(rows.length, 2);
    expect(rows.every((r) => r.personName == 'Rahul Sharma' && r.phoneNumber == '9876543210'), isTrue);
  });

  testWidgets('Bottom navigation switches cleanly forward and backward without getting stuck', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ExpenseTrackerApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.text('SpendTrace'), findsWidgets);

    // Go forward to Khatabook (index 2) & Summary (index 3)
    await tester.tap(find.text('Khatabook'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Khata Book'), findsOneWidget);

    await tester.tap(find.text('Summary'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('By Category').evaluate().isNotEmpty || find.text('No expenses in this period').evaluate().isNotEmpty, isTrue);

    // Switch back to lower-indexed tabs (Home & Transactions) — must not be stuck on Khatabook/Summary
    await tester.tap(find.text('Transactions'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Transactions Log'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Recent Transactions'), findsOneWidget);

    // Clear sqflite_common_ffi's internal txnSynchronized 10s FakeTimer before teardown
    await tester.pump(const Duration(seconds: 11));
  });

  test('SmsService.exportAllSmsJson handles missing SMS fields and emits valid structured JSON', () async {
    const channel = MethodChannel('com.expensetracker/sms_native');
    final tempDir = Directory.systemTemp.createTempSync('spendtrace_dump_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'getSmsCount') return 3;
      if (call.method == 'getSmsBatch') {
        return {
          'items': [
            {
              'id': 1,
              'address': 'HDFCBK',
              'body': 'Rs.450.00 debited from A/c **4321 at Swiggy on 10-12-26. Ref: REF99',
              'date': DateTime(2026, 12, 10, 13, 15).millisecondsSinceEpoch,
            },
            {
              'id': 2,
              'address': 'JIOINF',
              'body': 'Your OTP is 839201 for login.',
              'date': DateTime(2026, 12, 10, 14, 0).millisecondsSinceEpoch,
            },
            {
              'id': 3,
              'address': '',
              'body': '',
              'date': 0, // Missing/zero timestamp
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

    final service = SmsService(isSmsSupportedOverride: true);
    final result = await service.exportAllSmsJson(
      categories: defaultCategories,
      outputDirOverride: tempDir,
    );

    expect(result.totalSms, 3);
    expect(result.parsedFinancialCount, 1);
    expect(result.unparsedCount, 2);

    final file = File(result.cacheFilePath);
    expect(file.existsSync(), isTrue);
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final messages = decoded['messages'] as List<dynamic>;
    expect(messages.length, 3);
    expect((messages[0] as Map)['parsed']['amount'], 450.0);
    expect((messages[1] as Map)['parsed'], isNull);
    expect((messages[2] as Map)['date_iso'], isNull);
    expect((decoded['summary'] as Map)['total_sms'], 3);
  });
}
