// lib/core/services/sms_service.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import '../models/merchant_rule_model.dart';
import 'sms_parser_service.dart';

class _RecentDebit {
  final double amount;
  final DateTime date;
  _RecentDebit({required this.amount, required this.date});
}

class _CandidateTx {
  final Map<String, dynamic> item;
  final ParsedSmsResult parsed;
  final DateTime txDate;
  final bool isTopUpConfirmation;

  _CandidateTx({
    required this.item,
    required this.parsed,
    required this.txDate,
    required this.isTopUpConfirmation,
  });
}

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

  /// Fetch all raw SMS messages for analysis/export
  Future<List<Map<String, dynamic>>> fetchRawSmsList() async {
    return await _fetchNativeInboxSms();
  }

  /// Alias for backward compatibility
  Future<List<Map<String, dynamic>>> fetchRawDatasetForExport() async {
    return await _fetchNativeInboxSms();
  }

  /// Read all SMS from inbox, parse financial ones, and return as [TransactionModel] list.
  Future<List<TransactionModel>> readAndParseAll({
    required List<CategoryModel> categories,
    List<MerchantRuleModel>? userRules,
    Set<String> ignoredSenders = const {},
    DateTime? sinceDate,
    int? sinceTimestamp,
    void Function(int processed, int total)? onProgress,
  }) async {
    final effectiveSince = sinceDate?.millisecondsSinceEpoch ?? sinceTimestamp;
    final rawSmsList = await _fetchNativeInboxSms(sinceTimestamp: effectiveSince);
    final total = rawSmsList.length;
    if (total == 0) {
      onProgress?.call(0, 0);
      return [];
    }

    final parsedCandidates = <_CandidateTx>[];
    final allBankDebits = <_RecentDebit>[];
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

      final parsed = _parser.parse(
        body,
        sender: sender,
        smsDate: date,
        userRules: userRules,
      );
      if (!parsed.isFinancial || parsed.amount == null) continue;

      final txDate = parsed.date ?? date;
      final isTopUpConfirmation = body.toLowerCase().contains('loaded with') ||
          body.toLowerCase().contains('added to your wallet') ||
          body.toLowerCase().contains('credited to your rwallet');

      if (!isTopUpConfirmation && parsed.type == 'debit') {
        allBankDebits.add(_RecentDebit(amount: parsed.amount!, date: txDate));
      }

      parsedCandidates.add(_CandidateTx(
        item: item,
        parsed: parsed,
        txDate: txDate,
        isTopUpConfirmation: isTopUpConfirmation,
      ));
    }

    final results = <TransactionModel>[];
    final seenHashes = <String>{};

    for (final candidate in parsedCandidates) {
      final parsed = candidate.parsed;
      final body = candidate.item['body'] as String;
      final txDate = candidate.txDate;

      // Dual / Mirror SMS suppression:
      // If an SMS is a top-up confirmation and a matching Bank Debit occurred within 120s,
      // skip the top-up confirmation so it is not double-counted.
      if (candidate.isTopUpConfirmation) {
        final hasMatchingBankDebit = allBankDebits.any((b) =>
            (b.amount - parsed.amount!).abs() < 0.01 &&
            (b.date.difference(txDate).inSeconds).abs() <= 120);
        if (hasMatchingBankDebit) {
          continue;
        }
      }

      if (seenHashes.contains(parsed.hash)) continue;
      seenHashes.add(parsed.hash);

      final categoryId = _parser.matchCategory(
        body,
        parsed.merchant,
        categories,
        userRules: userRules,
      );

      final tx = TransactionModel(
        amount: parsed.amount!,
        type: parsed.type ?? TransactionType.debit,
        categoryId: categoryId,
        merchant: parsed.merchant,
        accountLast4: parsed.accountLast4,
        source: TransactionSource.sms,
        smsHash: parsed.hash,
        date: txDate,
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
      if (alert != null) {
        alerts.add(alert);
      }
    }
    return alerts;
  }

  /// Save content directly to Downloads directory using MediaStore on Android
  Future<String?> saveFileToDownloads({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    try {
      final result = await _nativeChannel.invokeMethod<String>('saveFileToDownloads', {
        'fileName': fileName,
        'content': content,
        'mimeType': mimeType,
      });
      return result;
    } catch (e) {
      debugPrint('Save to Downloads failed: $e');
      return null;
    }
  }

  /// Share content as a file attachment via Android Intent chooser
  Future<bool> shareFile({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    try {
      final result = await _nativeChannel.invokeMethod<bool>('shareFile', {
        'fileName': fileName,
        'content': content,
        'mimeType': mimeType,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('Share file failed: $e');
      return false;
    }
  }

  /// Fetch all unique senders from the native SMS inbox
  Future<Set<String>> getAllSenders() async {
    final rawSmsList = await _fetchNativeInboxSms();
    final senders = <String>{};
    for (final item in rawSmsList) {
      final sender = item['sender'] as String? ?? '';
      if (sender.trim().isNotEmpty) {
        senders.add(sender.trim());
      }
    }
    return senders;
  }
}
