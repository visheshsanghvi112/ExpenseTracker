// lib/core/services/sms_service.dart

import 'dart:convert';
import 'dart:io' show Directory, File, FileMode, Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import '../models/merchant_rule_model.dart';
import 'sms_parser_service.dart';

class _ParsedCandidate {
  final TransactionModel transaction;
  final String hash;
  final bool isTopUpConfirmation;
  final bool isMerchantConfirmation;
  final bool isBrokerPayoutNotice;

  const _ParsedCandidate({
    required this.transaction,
    required this.hash,
    required this.isTopUpConfirmation,
    required this.isMerchantConfirmation,
    required this.isBrokerPayoutNotice,
  });
}

class _ParseBatchInput {
  final List<Map<String, dynamic>> messages;
  final List<CategoryModel> categories;
  final List<MerchantRuleModel> userRules;
  final Set<String> ignoredSenders;
  final Set<String> ignoredHashes;
  final Set<String> ignoredPatterns;

  const _ParseBatchInput({
    required this.messages,
    required this.categories,
    required this.userRules,
    required this.ignoredSenders,
    required this.ignoredHashes,
    required this.ignoredPatterns,
  });
}

class _ParseBatchOutput {
  final List<_ParsedCandidate> candidates;
  final Map<int, List<DateTime>> bankDebitDatesByPaise;
  final Map<int, List<DateTime>> bankCreditDatesByPaise;
  final Map<String, double> latestBalances;
  final Map<String, DateTime> latestBalanceDates;

  const _ParseBatchOutput({
    required this.candidates,
    required this.bankDebitDatesByPaise,
    required this.bankCreditDatesByPaise,
    required this.latestBalances,
    required this.latestBalanceDates,
  });
}

bool _mightContainBalance(String lowerBody) {
  return lowerBody.contains('bal') ||
      lowerBody.contains('avl') ||
      lowerBody.contains('lien');
}

_ParseBatchOutput _parseSmsBatch(_ParseBatchInput input) {
  final parser = SmsParserService();
  final candidates = <_ParsedCandidate>[];
  final bankDebitDatesByPaise = <int, List<DateTime>>{};
  final bankCreditDatesByPaise = <int, List<DateTime>>{};
  final latestBalances = <String, double>{};
  final latestBalanceDates = <String, DateTime>{};
  final now = DateTime.now();

  for (final item in input.messages) {
    final sender = item['sender'] as String;
    final body = item['body'] as String;
    final date = item['date'] as DateTime;

    if (body.isEmpty) continue;

    final lowerSender = sender.trim().toLowerCase();
    final senderFamily = SmsService.extractSenderFamily(sender);
    if (input.ignoredSenders.contains(lowerSender) ||
        (senderFamily.isNotEmpty && input.ignoredSenders.contains(senderFamily))) {
      continue;
    }

    final lowerBody = body.toLowerCase();
    var matchedIgnoredPattern = false;
    for (final pat in input.ignoredPatterns) {
      if (pat.isNotEmpty && lowerBody.contains(pat)) {
        matchedIgnoredPattern = true;
        break;
      }
    }
    if (matchedIgnoredPattern) continue;

    if (_mightContainBalance(lowerBody)) {
      final avlBal = parser.extractAvailableBalance(body);
      if (avlBal != null && avlBal > 0) {
        final account = parser.extractAccount(body);
        if (account != null) {
          final prevDate = latestBalanceDates[account];
          if (prevDate == null || date.isAfter(prevDate)) {
            latestBalanceDates[account] = date;
            latestBalances[account] = avlBal;
          }
        }
      }
    }

    final parsed = parser.parse(
      body,
      sender: sender,
      smsDate: date,
      userRules: input.userRules,
    );
    if (!parsed.isFinancial || parsed.amount == null) continue;
    if (input.ignoredHashes.contains(parsed.hash)) continue;

    final txDate = parsed.date ?? date;
    final upSender = sender.toUpperCase();
    final isTopUpConfirmation = lowerBody.contains('loaded with') ||
        lowerBody.contains('added to your wallet') ||
        lowerBody.contains('credited to your rwallet');
    final isMerchantConfirmation = !isTopUpConfirmation &&
        (upSender.contains('SWIGGY') ||
            upSender.contains('PAYU') ||
            upSender.contains('EASEBZ') ||
            upSender.contains('MCDLVY'));
    final isBrokerPayoutNotice = upSender.contains('ANGONE');

    final paiseKey = (parsed.amount! * 100).round();
    if (!isTopUpConfirmation && !isMerchantConfirmation && parsed.type == TransactionType.debit) {
      bankDebitDatesByPaise.putIfAbsent(paiseKey, () => []).add(txDate);
    }
    if (!isBrokerPayoutNotice && parsed.type == TransactionType.credit) {
      bankCreditDatesByPaise.putIfAbsent(paiseKey, () => []).add(txDate);
    }

    final categoryId = parser.matchCategory(
      body,
      parsed.merchant,
      input.categories,
      userRules: input.userRules,
    );

    candidates.add(
      _ParsedCandidate(
        transaction: TransactionModel(
          amount: parsed.amount!,
          type: parsed.type ?? TransactionType.debit,
          categoryId: categoryId,
          merchant: parsed.merchant,
          accountLast4: parsed.accountLast4,
          source: TransactionSource.sms,
          smsHash: parsed.hash,
          date: txDate,
          rawSms: body,
          createdAt: now,
          availableBalance: parsed.availableBalance,
          needsReview: parsed.needsReview,
          parserVersion: SmsParserService.currentParserVersion,
        ),
        hash: parsed.hash,
        isTopUpConfirmation: isTopUpConfirmation,
        isMerchantConfirmation: isMerchantConfirmation,
        isBrokerPayoutNotice: isBrokerPayoutNotice,
      ),
    );
  }

  return _ParseBatchOutput(
    candidates: candidates,
    bankDebitDatesByPaise: bankDebitDatesByPaise,
    bankCreditDatesByPaise: bankCreditDatesByPaise,
    latestBalances: latestBalances,
    latestBalanceDates: latestBalanceDates,
  );
}

class SmsDumpPreviewItem {
  final String sender;
  final String body;
  final DateTime date;
  final String type;
  final double amount;
  final String? merchant;
  final String? accountLast4;
  final bool needsReview;
  final String? categoryName;

  const SmsDumpPreviewItem({
    required this.sender,
    required this.body,
    required this.date,
    required this.type,
    required this.amount,
    this.merchant,
    this.accountLast4,
    required this.needsReview,
    this.categoryName,
  });
}

class SmsDumpResult {
  final String cacheFilePath;
  final String? downloadsDisplayPath;
  final String fileName;
  final int totalSms;
  final int parsedFinancialCount;
  final int unparsedCount;
  final int needsReviewCount;
  final List<SmsDumpPreviewItem> financialSample;

  const SmsDumpResult({
    required this.cacheFilePath,
    this.downloadsDisplayPath,
    required this.fileName,
    required this.totalSms,
    required this.parsedFinancialCount,
    required this.unparsedCount,
    required this.needsReviewCount,
    this.financialSample = const [],
  });
}

class _DumpBatchInput {
  final List<Map<String, dynamic>> messages;
  final List<CategoryModel> categories;
  final List<MerchantRuleModel> userRules;

  const _DumpBatchInput({
    required this.messages,
    required this.categories,
    required this.userRules,
  });
}

class _DumpBatchOutput {
  final List<String> jsonEntries;
  final int parsedCount;
  final int unparsedCount;
  final int needsReviewCount;
  final List<SmsDumpPreviewItem> financialItems;

  const _DumpBatchOutput({
    required this.jsonEntries,
    required this.parsedCount,
    required this.unparsedCount,
    required this.needsReviewCount,
    required this.financialItems,
  });
}

_DumpBatchOutput _dumpSmsBatch(_DumpBatchInput input) {
  final parser = SmsParserService();
  final catById = <int, String>{
    for (final c in input.categories)
      if (c.id != null) c.id!: c.name,
  };

  final jsonEntries = <String>[];
  final financialItems = <SmsDumpPreviewItem>[];
  int parsedCount = 0;
  int unparsedCount = 0;
  int needsReviewCount = 0;

  for (final item in input.messages) {
    final id = item['id'];
    final sender = item['sender'] as String? ?? '';
    final body = item['body'] as String? ?? '';
    final date = item['date'] as DateTime?;
    final rawDateMs = item['rawDateMs'] as int? ?? 0;

    Map<String, dynamic>? parsedMap;
    try {
      final parsed = parser.parse(
        body,
        sender: sender,
        smsDate: date,
        userRules: input.userRules,
      );
      if (parsed.isFinancial && parsed.amount != null) {
        parsedCount++;
        if (parsed.needsReview) needsReviewCount++;
        final catId = parser.matchCategory(
          body,
          parsed.merchant,
          input.categories,
          userRules: input.userRules,
        );
        final catName = catId != null ? catById[catId] : null;
        parsedMap = {
          'is_financial': true,
          'type': parsed.type,
          'amount': parsed.amount,
          'merchant': parsed.merchant,
          'account_last4': parsed.accountLast4,
          'available_balance': parsed.availableBalance,
          'needs_review': parsed.needsReview,
          'category': catName,
        };
        if (financialItems.length < 60) {
          financialItems.add(
            SmsDumpPreviewItem(
              sender: sender,
              body: body,
              date: parsed.date ?? date ?? DateTime.now(),
              type: parsed.type ?? TransactionType.debit,
              amount: parsed.amount!,
              merchant: parsed.merchant,
              accountLast4: parsed.accountLast4,
              needsReview: parsed.needsReview,
              categoryName: catName,
            ),
          );
        }
      } else {
        unparsedCount++;
      }
    } catch (e) {
      unparsedCount++;
      parsedMap = {
        'is_financial': false,
        'error': e.toString(),
      };
    }

    final record = {
      'id': id,
      'sender': sender,
      'date_ms': rawDateMs,
      'date_iso': date?.toIso8601String(),
      'body': body,
      'parsed': parsedMap,
    };
    jsonEntries.add(jsonEncode(record));
  }

  return _DumpBatchOutput(
    jsonEntries: jsonEntries,
    parsedCount: parsedCount,
    unparsedCount: unparsedCount,
    needsReviewCount: needsReviewCount,
    financialItems: financialItems,
  );
}

class SmsService {
  final bool? _isSmsSupportedOverride;
  static const MethodChannel _nativeChannel = MethodChannel('com.expensetracker/sms_native');
  static const int _nativeBatchSize = 1500;

  SmsService({bool? isSmsSupportedOverride})
      : _isSmsSupportedOverride = isSmsSupportedOverride;

  Map<String, double> lastExtractedBalances = {};
  int? lastScannedMaxTimestampMs;

  static final RegExp _dltHeaderStripRe = RegExp(r'^[a-z]{2}-([a-z0-9]+)-[pstg]$', caseSensitive: false);
  static final RegExp _urlHostRe = RegExp(
    r'(?:https?:\/\/)?([a-z0-9\-]+(?:\.[a-z0-9\-]+)+)\/',
    caseSensitive: false,
  );
  static final RegExp _trailingTagRe = RegExp(
    r'(?:^|\s)(?:-|Team\s+|Regards[,:\s]+)\s*([A-Za-z][A-Za-z0-9\s]{3,22})\.?$',
    caseSensitive: false,
  );
  static const Set<String> _protectedBankTokens = {
    'bob', 'bobsms', 'bobtxn', 'hdfc', 'hdfcbk', 'sbi', 'sbibnk', 'sbiupi',
    'icici', 'icicib', 'axis', 'axisbk', 'kotak', 'yesbk', 'idfc', 'indusb',
    'federal', 'indusind', 'rbl', 'bandhan', 'idbi', 'cred', 'slice', 'jupiter',
    'pnb', 'canbnk', 'unionb', 'paytm', 'phonepe', 'gpay', 'swiggy', 'zomato',
    'blinkit', 'zepto', 'amazon', 'flipkart', 'myntra', 'nykaa', 'uber', 'ola',
    'rapido', 'airtel', 'jio', 'epfo', 'irctc', 'razorpay', 'payu', 'easebuzz',
    'cashfree', 'apple', 'google', 'bank', 'upi',
  };

  /// Normalizes DLT headers such as "AX-BOBSMS-S" -> "bobsms" for sender-family matching.
  static String extractSenderFamily(String sender) {
    final trimmed = sender.trim().toLowerCase();
    final m = _dltHeaderStripRe.firstMatch(trimmed);
    return m?.group(1) ?? trimmed;
  }

  /// Extracts a safe recurring spam signature (promo shortlink host or non-bank footer tag)
  /// from raw SMS text so blocking similar daily spam won't accidentally silence real banks.
  static String? extractSpamPatternFromRawSms(String? rawSms) {
    if (rawSms == null || rawSms.trim().isEmpty) return null;
    final trimmed = rawSms.trim();

    final urlMatch = _urlHostRe.firstMatch(trimmed);
    final host = urlMatch?.group(1)?.toLowerCase();
    if (host != null &&
        host.length >= 5 &&
        !_protectedBankTokens.any((b) => host.contains(b))) {
      return host;
    }

    final tagMatch = _trailingTagRe.firstMatch(trimmed);
    final tag = tagMatch?.group(1)?.trim().toLowerCase();
    if (tag != null &&
        tag.length >= 4 &&
        !_protectedBankTokens.any((b) => tag == b || tag.contains(b))) {
      return tag;
    }
    return null;
  }

  bool get isSmsSupportedPlatform => _isSmsSupportedOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Request READ_SMS permission.
  Future<PermissionStatus> requestPermissionStatus() async {
    if (!isSmsSupportedPlatform) return PermissionStatus.denied;
    return await Permission.sms.request();
  }

  /// Request READ_SMS permission.
  Future<bool> requestPermission() async {
    final status = await requestPermissionStatus();
    return status.isGranted;
  }

  /// Check current SMS permission status.
  Future<PermissionStatus> checkPermission() async {
    if (!isSmsSupportedPlatform) return PermissionStatus.denied;
    return await Permission.sms.status;
  }

  Map<String, dynamic> _normalizeRawSms(Map<dynamic, dynamic> rawMap) {
    final address = rawMap['address'] as String? ?? '';
    final body = rawMap['body'] as String? ?? '';
    final rawDate = rawMap['date'];
    final int rawDateMs = switch (rawDate) {
      int ms => ms,
      num ms => ms.toInt(),
      _ => 0,
    };
    final DateTime date = rawDateMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(rawDateMs)
        : DateTime.now();
    return {
      'id': rawMap['id'],
      'sender': address,
      'body': body,
      'date': date,
      'rawDateMs': rawDateMs,
    };
  }

  /// Stream SMS batches from Android ContentResolver directly into background isolate parsing,
  /// discarding raw SMS text after every batch so memory stays O(batch) for 10k-100k+ messages.
  Future<List<TransactionModel>> readAndParseAll({
    required List<CategoryModel> categories,
    List<MerchantRuleModel>? userRules,
    Set<String> ignoredSenders = const {},
    Set<String> ignoredHashes = const {},
    Set<String> ignoredPatterns = const {},
    DateTime? sinceDate,
    int? sinceTimestamp,
    void Function(int processed, int total)? onProgress,
  }) async {
    if (!isSmsSupportedPlatform) return [];

    final effectiveSince = sinceDate?.millisecondsSinceEpoch ?? sinceTimestamp;
    final rulesList = userRules ?? const <MerchantRuleModel>[];

    final parsedCandidates = <_ParsedCandidate>[];
    final allDebitDatesByPaise = <int, List<DateTime>>{};
    final allCreditDatesByPaise = <int, List<DateTime>>{};
    final latestBalances = <String, double>{};
    final latestBalanceDates = <String, DateTime>{};
    int maxTimestampMs = effectiveSince ?? 0;

    try {
      final totalCount = await _nativeChannel.invokeMethod<int>('getSmsCount', {
        if (effectiveSince != null && effectiveSince > 0) 'sinceTimestamp': effectiveSince,
      }) ?? 0;

      if (totalCount == 0) {
        onProgress?.call(0, 0);
        return [];
      }

      onProgress?.call(0, totalCount);

      int lastId = -1;
      bool hasMore = true;
      int processed = 0;
      final useBackgroundIsolate = !kIsWeb && totalCount > 200;

      while (hasMore) {
        final response = await _nativeChannel.invokeMapMethod<String, dynamic>('getSmsBatch', {
          'afterId': lastId,
          'batchSize': _nativeBatchSize,
          if (effectiveSince != null && effectiveSince > 0) 'sinceTimestamp': effectiveSince,
        });

        if (response == null) break;

        final rawItems = (response['items'] as List<dynamic>?) ?? const [];
        if (rawItems.isEmpty) break;

        final batchMessages = <Map<String, dynamic>>[];
        for (final item in rawItems) {
          if (item is Map) {
            final normalized = _normalizeRawSms(item);
            final dtMs = (normalized['date'] as DateTime).millisecondsSinceEpoch;
            if (dtMs > maxTimestampMs) {
              maxTimestampMs = dtMs;
            }
            batchMessages.add(normalized);
          }
        }

        lastId = (response['lastId'] as num?)?.toInt() ?? lastId;
        hasMore = (response['hasMore'] as bool?) ?? false;

        final input = _ParseBatchInput(
          messages: batchMessages,
          categories: categories,
          userRules: rulesList,
          ignoredSenders: ignoredSenders,
          ignoredHashes: ignoredHashes,
          ignoredPatterns: ignoredPatterns,
        );

        final output = useBackgroundIsolate
            ? await compute(_parseSmsBatch, input)
            : _parseSmsBatch(input);

        parsedCandidates.addAll(output.candidates);

        for (final entry in output.bankDebitDatesByPaise.entries) {
          allDebitDatesByPaise.putIfAbsent(entry.key, () => []).addAll(entry.value);
        }
        for (final entry in output.bankCreditDatesByPaise.entries) {
          allCreditDatesByPaise.putIfAbsent(entry.key, () => []).addAll(entry.value);
        }

        for (final entry in output.latestBalanceDates.entries) {
          final prevDate = latestBalanceDates[entry.key];
          if (prevDate == null || entry.value.isAfter(prevDate)) {
            latestBalanceDates[entry.key] = entry.value;
            latestBalances[entry.key] = output.latestBalances[entry.key]!;
          }
        }

        processed += batchMessages.length;
        onProgress?.call(processed > totalCount ? totalCount : processed, totalCount);
      }

      final results = <TransactionModel>[];
      final seenHashes = <String>{};

      // Sort newest-first so returned list matches UI ordering immediately
      parsedCandidates.sort((a, b) => b.transaction.date.compareTo(a.transaction.date));

      for (final candidate in parsedCandidates) {
        if (candidate.isTopUpConfirmation || candidate.isMerchantConfirmation) {
          final tx = candidate.transaction;
          final paiseKey = (tx.amount * 100).round();
          final maxDeltaSec = candidate.isMerchantConfirmation ? 300 : 120;
          // Check paiseKey and +/-1 paise for floating rounding edge cases in O(1)
          final hasMatchingBankDebit = [paiseKey - 1, paiseKey, paiseKey + 1].any((k) {
            final dates = allDebitDatesByPaise[k];
            if (dates == null) return false;
            return dates.any((d) => d.difference(tx.date).inSeconds.abs() <= maxDeltaSec);
          });
          if (hasMatchingBankDebit) {
            continue;
          }
        }
        if (candidate.isBrokerPayoutNotice && candidate.transaction.type == TransactionType.credit) {
          final tx = candidate.transaction;
          final paiseKey = (tx.amount * 100).round();
          final hasMatchingBankCredit = [paiseKey - 1, paiseKey, paiseKey + 1].any((k) {
            final dates = allCreditDatesByPaise[k];
            if (dates == null) return false;
            return dates.any((d) => d.difference(tx.date).inHours.abs() <= 24);
          });
          if (hasMatchingBankCredit) {
            continue;
          }
        }

        if (seenHashes.contains(candidate.hash)) continue;
        seenHashes.add(candidate.hash);
        results.add(candidate.transaction);
      }

      if (latestBalances.isNotEmpty) {
        lastExtractedBalances = {...lastExtractedBalances, ...latestBalances};
      }
      if (maxTimestampMs > 0) {
        lastScannedMaxTimestampMs = maxTimestampMs;
      }

      onProgress?.call(totalCount, totalCount);
      return results;
    } on MissingPluginException {
      return [];
    } on PlatformException catch (e) {
      debugPrint('Native SMS Query error (${e.code}): ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('Native SMS Query error: $e');
      rethrow;
    }
  }

  /// Streams every SMS from Android Inbox into a structured JSON file (with raw SMS + parser preview)
  /// so the user can export & share their real SMS dataset for parser tuning without OOM.
  Future<SmsDumpResult> exportAllSmsJson({
    required List<CategoryModel> categories,
    List<MerchantRuleModel>? userRules,
    Directory? outputDirOverride,
    void Function(int processed, int total)? onProgress,
  }) async {
    if (!isSmsSupportedPlatform) {
      throw UnsupportedError('SMS capture is only supported on Android.');
    }

    final rulesList = userRules ?? const <MerchantRuleModel>[];
    String? cacheDirPath = outputDirOverride?.path;
    if (cacheDirPath == null) {
      try {
        cacheDirPath = await _nativeChannel.invokeMethod<String>('getCacheDir');
      } catch (_) {}
      cacheDirPath ??= Directory.systemTemp.path;
    }

    final now = DateTime.now();
    final stamp = '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
    final fileName = 'spendtrace_sms_dump_$stamp.json';
    final sep = cacheDirPath.endsWith('/') ? '' : '/';
    final cacheFile = File('$cacheDirPath$sep$fileName');

    final totalCount = await _nativeChannel.invokeMethod<int>('getSmsCount', <String, dynamic>{}) ?? 0;
    onProgress?.call(0, totalCount);

    final sink = cacheFile.openWrite(mode: FileMode.write, encoding: utf8);
    int totalProcessed = 0;
    int totalParsed = 0;
    int totalUnparsed = 0;
    int totalNeedsReview = 0;
    final sample = <SmsDumpPreviewItem>[];
    bool firstEntry = true;

    try {
      sink.writeln('{');
      sink.writeln('  "schema_version": 1,');
      sink.writeln('  "exported_at": ${jsonEncode(now.toIso8601String())},');
      sink.writeln('  "messages": [');

      int lastId = -1;
      bool hasMore = totalCount > 0;
      final useBackgroundIsolate = !kIsWeb && totalCount > 200;

      while (hasMore) {
        final response = await _nativeChannel.invokeMapMethod<String, dynamic>('getSmsBatch', {
          'afterId': lastId,
          'batchSize': _nativeBatchSize,
        });
        if (response == null) break;

        final rawItems = (response['items'] as List<dynamic>?) ?? const [];
        if (rawItems.isEmpty) break;

        final batchMessages = <Map<String, dynamic>>[];
        for (final item in rawItems) {
          if (item is Map) {
            final normalized = _normalizeRawSms(item);
            final rawDateMs = normalized['rawDateMs'] as int;
            batchMessages.add({
              'id': normalized['id'],
              'sender': normalized['sender'],
              'body': normalized['body'],
              'date': rawDateMs > 0 ? normalized['date'] : null,
              'rawDateMs': rawDateMs,
            });
          }
        }

        lastId = (response['lastId'] as num?)?.toInt() ?? lastId;
        hasMore = (response['hasMore'] as bool?) ?? false;

        final input = _DumpBatchInput(
          messages: batchMessages,
          categories: categories,
          userRules: rulesList,
        );
        final output = useBackgroundIsolate
            ? await compute(_dumpSmsBatch, input)
            : _dumpSmsBatch(input);

        for (final line in output.jsonEntries) {
          if (!firstEntry) {
            sink.writeln(',');
          }
          firstEntry = false;
          sink.write('    $line');
        }

        totalParsed += output.parsedCount;
        totalUnparsed += output.unparsedCount;
        totalNeedsReview += output.needsReviewCount;
        if (output.financialItems.isNotEmpty) {
          sample.addAll(output.financialItems);
          if (sample.length > 60) {
            sample.removeRange(0, sample.length - 60);
          }
        }

        totalProcessed += batchMessages.length;
        onProgress?.call(
          totalCount > 0 && totalProcessed > totalCount ? totalCount : totalProcessed,
          totalCount,
        );
      }

      sink.writeln('');
      sink.writeln('  ],');
      sink.writeln('  "summary": {');
      sink.writeln('    "total_sms": $totalProcessed,');
      sink.writeln('    "parsed_financial_count": $totalParsed,');
      sink.writeln('    "unparsed_count": $totalUnparsed,');
      sink.writeln('    "needs_review_count": $totalNeedsReview');
      sink.writeln('  }');
      sink.writeln('}');
      await sink.flush();
    } finally {
      await sink.close();
    }

    String? downloadsDisplayPath;
    try {
      final saved = await _nativeChannel.invokeMapMethod<String, dynamic>('saveExportToDownloads', {
        'sourcePath': cacheFile.path,
        'fileName': fileName,
        'mimeType': 'application/json',
      });
      downloadsDisplayPath = saved?['displayPath'] as String?;
    } catch (_) {
      // Non-fatal in tests or if Downloads copy fails; cacheFile is still shareable.
    }

    return SmsDumpResult(
      cacheFilePath: cacheFile.path,
      downloadsDisplayPath: downloadsDisplayPath,
      fileName: fileName,
      totalSms: totalProcessed,
      parsedFinancialCount: totalParsed,
      unparsedCount: totalUnparsed,
      needsReviewCount: totalNeedsReview,
      financialSample: sample,
    );
  }

  Future<void> shareExportedFile(String cacheFilePath, {String title = 'Share SpendTrace SMS Dump'}) async {
    if (!isSmsSupportedPlatform) return;
    await _nativeChannel.invokeMethod('shareExportFile', {
      'sourcePath': cacheFilePath,
      'mimeType': '*/*',
      'title': title,
    });
  }
}
