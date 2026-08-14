// lib/core/services/sms_service.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import 'sms_parser_service.dart';

class SmsService {
  final SmsParserService _parser;
  static const MethodChannel _nativeChannel = MethodChannel('com.expensetracker/sms_native');

  SmsService(this._parser);

  Map<String, double> lastExtractedBalances = {};

  /// Request READ_SMS permission.
  Future<bool> requestPermission() async {
    final status = await Permission.sms.request();
    return status.isGranted;
  }

  /// Check current SMS permission status.
  Future<PermissionStatus> checkPermission() async {
    return await Permission.sms.status;
  }

  /// Fetch all inbox SMS directly from Android ContentResolver with no arbitrary limits.
  Future<List<Map<String, dynamic>>> _fetchNativeInboxSms({int? sinceTimestamp}) async {
    try {
      final List<dynamic>? rawResult = sinceTimestamp != null && sinceTimestamp > 0
          ? await _nativeChannel.invokeMethod('getSmsSince', {'sinceTimestamp': sinceTimestamp, 'limit': 50000})
          : await _nativeChannel.invokeMethod('getAllInboxSms', {'limit': 50000});

      if (rawResult == null) return [];

      return rawResult.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        final address = map['address'] as String? ?? '';
        final body = map['body'] as String? ?? '';
        final rawDate = map['date'];
        DateTime date;
        if (rawDate is int) {
          date = DateTime.fromMillisecondsSinceEpoch(rawDate);
        } else if (rawDate is num) {
          date = DateTime.fromMillisecondsSinceEpoch(rawDate.toInt());
        } else {
          date = DateTime.now();
        }

        return {
          'sender': address,
          'body': body,
          'date': date,
        };
      }).toList();
    } catch (e) {
      debugPrint('Native SMS Query error: $e');
      return [];
    }
  }

  /// Read all SMS from inbox, parse financial ones, and return as [TransactionModel] list.
  Future<List<TransactionModel>> readAndParseAll({
    required List<CategoryModel> categories,
    Set<String> ignoredSenders = const {},
    DateTime? sinceDate,
    int? sinceTimestamp,
    void Function(int processed, int total)? onProgress,
  }) async {
    // Resolve sinceTimestamp from sinceDate if provided
    final effectiveSince = sinceDate?.millisecondsSinceEpoch ?? sinceTimestamp;
    final rawSmsList = await _fetchNativeInboxSms(sinceTimestamp: effectiveSince);
    final total = rawSmsList.length;
    if (total == 0) {
      onProgress?.call(0, 0);
      return [];
    }

    final results = <TransactionModel>[];
    int processed = 0;

    final latestBalances = <String, double>{};
    final latestBalanceDates = <String, DateTime>{};

    for (final item in rawSmsList) {
      processed++;
      if (processed % 25 == 0 || processed == total) {
        onProgress?.call(processed, total);
      }

      final sender = item['sender'] as String;
      final body = item['body'] as String;
      final date = item['date'] as DateTime;

      if (body.isEmpty) continue;

      // Extract balance chronologically across ALL bank SMS
      final account = _parser.extractAccount(body);
      final avlBal = _parser.extractAvailableBalance(body);
      if (account != null && avlBal != null && avlBal > 0) {
        if (!latestBalanceDates.containsKey(account) || date.isAfter(latestBalanceDates[account]!)) {
          latestBalanceDates[account] = date;
          latestBalances[account] = avlBal;
        }
      }

      if (ignoredSenders.contains(sender.toLowerCase())) continue;

      final parsed = _parser.parse(body, sender: sender, smsDate: date);
      if (!parsed.isFinancial) continue;
      if (parsed.amount == null) continue;

      final categoryId = _parser.matchCategory(body, parsed.merchant, categories);

      final tx = TransactionModel(
        amount: parsed.amount!,
        type: parsed.type ?? TransactionType.debit,
        categoryId: categoryId,
        merchant: parsed.merchant,
        accountLast4: parsed.accountLast4,
        source: TransactionSource.sms,
        smsHash: parsed.hash,
        date: parsed.date ?? date,
        rawSms: body,
        createdAt: DateTime.now(),
        availableBalance: parsed.availableBalance,
        needsReview: parsed.needsReview,
      );

      results.add(tx);
    }

    lastExtractedBalances = latestBalances;
    onProgress?.call(total, total);
    return results;
  }

  /// Scan inbox for upcoming Credit Card and SIP Bill Alerts
  Future<List<SmsBillAlert>> fetchBillAlerts() async {
    final alerts = <SmsBillAlert>[];
    final rawSmsList = await _fetchNativeInboxSms();

    for (final item in rawSmsList) {
      final sender = item['sender'] as String;
      final body = item['body'] as String;
      final date = item['date'] as DateTime;
      final alert = _parser.extractBillAlert(body, sender: sender, smsDate: date);
      if (alert != null) alerts.add(alert);
    }
    return alerts;
  }

  /// Get all raw SMS inbox entries for dataset export
  Future<List<Map<String, dynamic>>> fetchRawSmsList() async {
    final rawList = await _fetchNativeInboxSms();
    return rawList.map((m) => {
      'sender': m['sender'],
      'body': m['body'],
      'date': (m['date'] as DateTime).toIso8601String(),
    }).toList();
  }

  /// Export raw SMS inbox dataset as formatted JSON string
  Future<String> exportRawSmsJson() async {
    final rawList = await fetchRawSmsList();
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'export_date': DateTime.now().toIso8601String(),
      'total_sms_count': rawList.length,
      'messages': rawList,
    });
  }

  /// Get unique senders from inbox.
  Future<Set<String>> getAllSenders() async {
    try {
      final rawList = await _fetchNativeInboxSms();
      return rawList
          .map((m) => m['sender'] as String)
          .where((s) => s.isNotEmpty)
          .toSet();
    } catch (_) {
      return {'HDFCBK', 'SBIINB', 'ICICIB', 'GPAY', 'PAYTM'};
    }
  }
}
