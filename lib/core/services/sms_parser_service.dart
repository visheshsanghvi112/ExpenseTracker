// lib/core/services/sms_parser_service.dart
//
// High-Accuracy SMS Parsing & Smart Category Predictor Engine for Indian Banks,
// Bank of Baroda (BOB), SBI, HDFC, ICICI, Axis, Kotak, PNB, Canara, IDFC, IndusInd,
// UPI Apps (GPay, PhonePe, Paytm, CRED), Quick Commerce, E-Commerce, Transit & ATM Cash.

import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/category_model.dart';

class SmsBillAlert {
  final String title;
  final double amount;
  final DateTime dueDate;
  final String type; // 'credit_card' | 'sip' | 'bill'

  const SmsBillAlert({
    required this.title,
    required this.amount,
    required this.dueDate,
    required this.type,
  });
}

class ParsedSmsResult {
  final double? amount;
  final String? type; // 'debit' | 'credit'
  final String? merchant;
  final String? accountLast4;
  final DateTime? date;
  final String hash;
  final bool isFinancial;
  final double? availableBalance;
  final bool needsReview;

  const ParsedSmsResult({
    this.amount,
    this.type,
    this.merchant,
    this.accountLast4,
    this.date,
    required this.hash,
    required this.isFinancial,
    this.availableBalance,
    this.needsReview = false,
  });
}

class SmsParserService {
  // ─────────────────────────────────────────────
  // REGEX ENGINE & PATTERNS
  // ─────────────────────────────────────────────

  // Amount patterns: Rs.1,234.56 | INR 1234.56 | ₹1,234 | Rs 1200 | loaded with 500.0 | debited by 450.00
  static final _amountRe = RegExp(
    r'(?:Rs\.?|INR|₹|loaded with|debited by|credited by)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  // Available balance patterns: AvlBal:Rs132340.81 | Avlbl Amt:Rs.187829.81 | Available balance is 1000 | Total Bal:Rs.187829.81
  static final _avlBalRe = RegExp(
    r'(?:AvlBal|Avlbl Amt|Available balance|Total Bal|Avl Bal|Available Balance|Bal|Available Balance Rs\.?|Net Bal|Closing Bal)[:\s]*(?:is\s*)?(?:Rs\.?|INR|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  // Debit signals (including Bank of Baroda "Dr." and "Dr. from")
  static final _debitRe = RegExp(
    r'\b(?:debited|debit|spent|paid|withdrawn|purchase|deducted|charged|'
    r'payment of|sent|transferred out|cash withdrawal|used at|paid to|sent to|Dr\.|Dr|loaded with|autopay|debited for)\b',
    caseSensitive: false,
  );

  // Credit signals (including Bank of Baroda "Credited to", "Cr. to", "credited with")
  static final _creditRe = RegExp(
    r'\b(?:credited|credit|received|refund|cashback|deposited|'
    r'added|reward|reversal|transferred to your|salary|stipend|dividend|Credited to|credited with|Cr\.|Cr)\b',
    caseSensitive: false,
  );

  // Merchant & Recipient extractors
  static final _merchantCrToVpaRe = RegExp(
    r'\bCr\.\s+to\s+([a-zA-Z0-9._@-]{3,60})',
    caseSensitive: false,
  );
  static final _merchantThruByRe = RegExp(
    r"\bby\s+([A-Za-z0-9][A-Za-z0-9 .&\-']{1,40}?)(?:\s*(?:\.|\,|\;|\$|\bTotal\b|\bAvlBal\b))",
    caseSensitive: false,
  );
  static final _merchantAtRe = RegExp(
    r"\bat\s+([A-Za-z0-9][A-Za-z0-9 .&\-']{1,40}?)(?:\s*(?:\b(?:on|via|for|Ref|UPI|using|your|is|has)\b|\.|\,)|\$)",
    caseSensitive: false,
  );
  static final _merchantToRe = RegExp(
    r"\b(?:to|paid to|sent to|transfer to)\s+([A-Za-z0-9][A-Za-z0-9 .&\-']{1,40}?)(?:\s*(?:\b(?:on|via|for|Ref|UPI|using|your|is|has|a\/c|ac)\b|\.|\,)|\$)",
    caseSensitive: false,
  );
  static final _merchantFromRe = RegExp(
    r"\b(?:from|received from|credited from)\s+([A-Za-z0-9][A-Za-z0-9 .&\-']{1,40}?)(?:\s*(?:\b(?:on|via|for|Ref|UPI|using|your|is|has|a\/c|ac)\b|\.|\,)|\$)",
    caseSensitive: false,
  );
  static final _merchantAtmRe = RegExp(
    r"\b(?:WDL-ATM|ATM WDL|ATM)\s*[-:]?\s*([A-Za-z0-9 .&\-']{2,30})",
    caseSensitive: false,
  );
  static final _merchantVpaRe = RegExp(
    r'(?:VPA|UPI ID|UPI-ID)[:\s]+([a-zA-Z0-9._@-]{3,50})',
    caseSensitive: false,
  );

  // Account / Card last 4 digits (handles BOB A/C XXXXXX7059, A/c ...7059, Card XXXXXX4359)
  static final _accountRe = RegExp(
    r'(?:A\/C|A\/c|Ac|acct|account|card|debit card|credit card)[:\s*x.]*([Xx*.]{0,8}(\d{4}))',
    caseSensitive: false,
  );

  // Date patterns inside SMS body
  static final _dateDmyRe =
      RegExp(r'\b(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{2,4})\b');
  static final _dateMonthRe = RegExp(
    r'\b(\d{1,2})[\s\-]'
    r'(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)'
    r'[\s\-](\d{2,4})\b',
    caseSensitive: false,
  );

  // Comprehensive financial sender patterns for Indian Telecom headers
  static final _financialSenderRe = RegExp(
    r'^(?:[A-Za-z]{2}-)?'
    r'(?:BOBSMS|BOBTXN|BOB|HDFCBK|SBIINB|SBIBNK|ICICIB|AXISBK|KOTAKB|YESBK|IDFCBK|IDFCFB|AUBK|'
    r'INDUSB|PNBSMS|BOIIND|CANBNK|UNIONB|IOBSMS|CENTBK|SYNDBK|PAYTMB|AIRTEL|JIOPAY|'
    r'GPAY|PAYTM|PHONEPE|BHIMUPI|NSDLPB|FREECRG|AMZNPAY|ATMSBI|FEDERAL|RBLBNK|'
    r'SBICRD|HDFCCRD|ICICRD|AXISCRD|KOTKBK|INDBNK|BANDHAN|UCOBNK|MAHABK|'
    r'CSFB|BARODAB|CORPBK|DENABNK|VIJBNK|ALBANK|OABANK|CRED|ONECRD|'
    r'SLICEC|UNICRD|MOBIKW|SLICEP|FIACNT|JUPITR|NSPAY|SWIGGY|ZOMATO|IRSMSa|'
    r'IPPB|UJJIVN|ESAF|JSFB|NAVIPY)',
    caseSensitive: false,
  );

  static final _hasAmountRe = RegExp(
    r'(?:Rs\.?|INR|₹|loaded with|debited by|credited by)\s*[\d,]+',
    caseSensitive: false,
  );

  // Anti-Spam & Fake Credit Bait Signals (Excludes genuine bank messages)
  static final _spamBaitRe = RegExp(
    r'\b(?:claim|bonus|congrats|congratulations|winner|rummy|poker|dream11|'
    r'spin|expires in|apply now|pre-approved loan|loan approved|cashback of up to|'
    r'win up to|limited time offer|click here|tap here|http:\/\/|https:\/\/|bit\.ly|t\.co|\.link)\b',
    caseSensitive: false,
  );

  // Personal Mobile Number Sender Regex
  static final _phoneSenderRe = RegExp(r'^(?:\+?91)?[6-9]\d{9}$');

  // Ref / Txn ID / Account verification pattern
  static final _txRefOrAccountRe = RegExp(
    r'(?:A\/c|A\/C|Ac|acct|account|card|UPI|Ref|Txn|IMPS|NEFT|RTGS|VPA|AvlBal|Avlbl|Total Bal|Dr\.|Cr\.|debited|credited)',
    caseSensitive: false,
  );

  // ─────────────────────────────────────────────
  // PARSER MAIN ENTRY
  // ─────────────────────────────────────────────

  ParsedSmsResult parse(String body, {String? sender, DateTime? smsDate}) {
    final hash = _buildHash(body);

    if (!isFinancialSms(body, sender: sender)) {
      return ParsedSmsResult(hash: hash, isFinancial: false);
    }

    final amount = extractAmount(body);
    if (amount == null || amount <= 0) {
      return ParsedSmsResult(hash: hash, isFinancial: false);
    }

    final type = extractType(body);
    final merchant = extractMerchant(body);
    final account = extractAccount(body);
    final date = extractDate(body) ?? smsDate ?? DateTime.now();
    final avlBal = extractAvailableBalance(body);

    final needsReview = merchant == null ||
        merchant.trim().isEmpty ||
        merchant.toLowerCase() == 'other expense' ||
        merchant.toLowerCase() == 'upi merchant' ||
        merchant.toLowerCase() == 'paytm merchant qr';

    return ParsedSmsResult(
      amount: amount,
      type: type,
      merchant: merchant,
      accountLast4: account,
      date: date,
      hash: hash,
      isFinancial: true,
      availableBalance: avlBal,
      needsReview: needsReview,
    );
  }

  SmsBillAlert? extractBillAlert(String body, {String? sender, DateTime? smsDate}) {
    final lower = body.toLowerCase();
    final hasDueKeyword = lower.contains('due date') ||
        lower.contains('payment due') ||
        lower.contains('due on') ||
        lower.contains('total amount due') ||
        lower.contains('bill due');

    final hasSipKeyword = lower.contains('sip') ||
        lower.contains('mutual fund') ||
        lower.contains('e-mandate') ||
        lower.contains('autopay scheduled');

    if (!hasDueKeyword && !hasSipKeyword) return null;

    final amount = extractAmount(body);
    if (amount == null || amount <= 0) return null;

    final date = extractDate(body) ?? smsDate ?? DateTime.now();
    final now = DateTime.now();

    if (date.isBefore(now.subtract(const Duration(days: 1))) || date.isAfter(now.add(const Duration(days: 30)))) {
      return null;
    }

    String title = 'Upcoming Bill Due';
    String alertType = 'bill';

    if (hasSipKeyword) {
      title = 'SIP Investment Scheduled';
      alertType = 'sip';
    } else if (lower.contains('card') || lower.contains('credit card') || (sender != null && sender.contains('CRD'))) {
      title = 'Credit Card Bill Due';
      alertType = 'credit_card';
    }

    return SmsBillAlert(
      title: title,
      amount: amount,
      dueDate: date,
      type: alertType,
    );
  }

  double? extractAvailableBalance(String body) {
    final match = _avlBalRe.firstMatch(body);
    if (match == null) return null;
    final raw = match.group(1)!.replaceAll(',', '');
    return double.tryParse(raw);
  }

  // ─────────────────────────────────────────────
  // INDIVIDUAL EXTRACTORS & ANTI-SPAM DEFENSE
  // ─────────────────────────────────────────────

  bool isFinancialSms(String body, {String? sender}) {
    // 1. Check if sender is personal phone number
    if (sender != null && _phoneSenderRe.hasMatch(sender.trim())) return false;

    // 2. Reject spam bait ONLY IF it's not an official bank sender
    final isOfficialSender = sender != null && _financialSenderRe.hasMatch(sender.trim());
    if (!isOfficialSender && _spamBaitRe.hasMatch(body)) return false;

    // 3. Official sender path
    if (isOfficialSender) {
      return _hasAmountRe.hasMatch(body) &&
          (_debitRe.hasMatch(body) || _creditRe.hasMatch(body) || body.contains('credited') || body.contains('debited'));
    }

    // 4. Fallback for unrecognised senders: MUST have amount AND debit/credit keyword AND bank account/ref verification
    return _hasAmountRe.hasMatch(body) &&
        (_debitRe.hasMatch(body) || _creditRe.hasMatch(body)) &&
        _txRefOrAccountRe.hasMatch(body);
  }

  double? extractAmount(String body) {
    final match = _amountRe.firstMatch(body);
    if (match == null) return null;
    final raw = match.group(1)!.replaceAll(',', '');
    return double.tryParse(raw);
  }

  String extractType(String body) {
    // Check Bank of Baroda & standard debit signals
    if (body.contains('Dr.') || body.contains('Dr from') || body.contains('debited') || body.contains('spent') || body.contains('loaded with')) {
      // Check if it's explicitly a credit message
      if (body.contains('Credited to') || body.contains('credited with') || (body.contains('Cr. to') && !body.contains('Dr.'))) {
        return 'credit';
      }
      return 'debit';
    }
    if (body.contains('Credited') || body.contains('credited') || body.contains('Cr. to') || body.contains('refund') || body.contains('salary')) {
      return 'credit';
    }
    final debitScore = _debitRe.allMatches(body).length;
    final creditScore = _creditRe.allMatches(body).length;
    if (creditScore > debitScore) return 'credit';
    return 'debit';
  }

  String? extractMerchant(String body) {
    // 1. Try BOB "Cr. to VPA" pattern (e.g. Cr. to blinkit1.paytm@hdfcbank, Cr. to airbnbpaymentsi...)
    final crToMatch = _merchantCrToVpaRe.firstMatch(body);
    if (crToMatch != null) {
      final vpa = crToMatch.group(1)?.trim();
      if (vpa != null && vpa.isNotEmpty) return _cleanVpaMerchant(vpa);
    }

    // 2. Try "by MERCHANT" pattern (e.g. by SECURITIES AND)
    final byMatch = _merchantThruByRe.firstMatch(body);
    if (byMatch != null) {
      final m = byMatch.group(1)?.trim();
      if (m != null && m.length > 1) return _cleanMerchant(m);
    }

    // 3. Try ATM Withdrawal pattern
    final atmMatch = _merchantAtmRe.firstMatch(body);
    if (atmMatch != null) {
      final loc = atmMatch.group(1)?.trim();
      if (loc != null && loc.isNotEmpty) return 'ATM Cash (${_cleanMerchant(loc)})';
      return 'ATM Withdrawal';
    }

    // 4. Try Metro Card / Transit
    if (body.contains('Mumbai Metro') || body.contains('Metro-3')) {
      return 'Mumbai Metro Card';
    }

    // 5. Try "at MERCHANT"
    final atMatch = _merchantAtRe.firstMatch(body);
    if (atMatch != null) {
      final m = atMatch.group(1)?.trim();
      if (m != null && m.length > 1) return _cleanMerchant(m);
    }

    // 6. Try VPA (UPI ID)
    final vpaMatch = _merchantVpaRe.firstMatch(body);
    if (vpaMatch != null) {
      final m = vpaMatch.group(1)?.trim();
      if (m != null && m.length > 1) return _cleanVpaMerchant(m);
    }

    // 7. Try "to PERSON/STORE" or "paid to PERSON"
    final toMatch = _merchantToRe.firstMatch(body);
    if (toMatch != null) {
      final m = toMatch.group(1)?.trim();
      if (m != null && m.length > 1) return _cleanMerchant(m);
    }

    // 8. Try "from PERSON/COMPANY"
    final fromMatch = _merchantFromRe.firstMatch(body);
    if (fromMatch != null) {
      final m = fromMatch.group(1)?.trim();
      if (m != null && m.length > 1) return _cleanMerchant(m);
    }

    return null;
  }

  String? extractAccount(String body) {
    final match = _accountRe.firstMatch(body);
    if (match == null) return null;
    return match.group(2);
  }

  DateTime? extractDate(String body) {
    final mMatch = _dateMonthRe.firstMatch(body);
    if (mMatch != null) {
      final day = int.tryParse(mMatch.group(1)!);
      final month = _monthFromAbbr(mMatch.group(2)!);
      final yearRaw = int.tryParse(mMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null) {
        return DateTime(year, month, day);
      }
    }

    final dMatch = _dateDmyRe.firstMatch(body);
    if (dMatch != null) {
      final day = int.tryParse(dMatch.group(1)!);
      final month = int.tryParse(dMatch.group(2)!);
      final yearRaw = int.tryParse(dMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null && month <= 12 && day <= 31) {
        return DateTime(year, month, day);
      }
    }

    return null;
  }

  // ─────────────────────────────────────────────
  // GOD-LEVEL SMART CATEGORY PREDICTOR ENGINE
  // ─────────────────────────────────────────────

  int? matchCategory(
    String body,
    String? merchant,
    List<CategoryModel> categories,
  ) {
    final haystack =
        '${merchant ?? ''} $body'.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

    // 1. Check Metro / Transit
    if (haystack.contains('metro') || haystack.contains('ncmc')) {
      final travelCat = _findCategoryByName(categories, 'Travel, Cabs & Stays');
      if (travelCat != null) return travelCat.id;
    }

    // 2. Check ATM / Cash Override
    if (haystack.contains('atm') ||
        haystack.contains('cash withdrawal') ||
        haystack.contains('cash removed') ||
        haystack.contains('self withdrawal')) {
      final atmCat = _findCategoryByName(categories, 'ATM & Cash');
      if (atmCat != null) return atmCat.id;
    }

    // 3. Check Salary & Income Override
    if (haystack.contains('salary') ||
        haystack.contains('stipend') ||
        haystack.contains('payroll') ||
        haystack.contains('dividend') ||
        haystack.contains('neft utr')) {
      final salCat = _findCategoryByName(categories, 'Salary & Income');
      if (salCat != null) return salCat.id;
    }

    // 4. Check Stays & Airbnb Override
    if (haystack.contains('airbnb') ||
        haystack.contains('oyo') ||
        haystack.contains('makemytrip') ||
        haystack.contains('booking.com') ||
        haystack.contains('agoda') ||
        haystack.contains('homestay') ||
        haystack.contains('hotel')) {
      final travelCat = _findCategoryByName(categories, 'Travel, Cabs & Stays');
      if (travelCat != null) return travelCat.id;
    }

    // 5. Weighted Keyword Matcher
    CategoryModel? otherCat;
    int? bestId;
    int bestScore = 0;

    for (final cat in categories) {
      if (cat.name == 'Other') {
        otherCat = cat;
        continue;
      }
      int score = 0;
      for (final kw in cat.keywords) {
        final kwLower = kw.toLowerCase().trim();
        if (kwLower.isEmpty) continue;
        if (haystack.contains(kwLower)) {
          if (merchant != null && merchant.toLowerCase().contains(kwLower)) {
            score += 100 + (kwLower.length * 5);
          } else {
            score += kwLower.length * 3;
          }
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestId = cat.id;
      }
    }

    if (bestId != null) return bestId;

    // 6. P2P Friend Transfer Fallback
    if (haystack.contains('sent to') ||
        haystack.contains('paid to') ||
        haystack.contains('transferred to') ||
        haystack.contains('upi ref no')) {
      final p2pCat = _findCategoryByName(categories, 'Peer / Friend Transfer');
      if (p2pCat != null) return p2pCat.id;
    }

    return otherCat?.id;
  }

  CategoryModel? _findCategoryByName(List<CategoryModel> categories, String name) {
    for (final cat in categories) {
      if (cat.name == name) return cat;
    }
    return null;
  }

  String _buildHash(String body) {
    final bytes = utf8.encode(body.trim().toLowerCase());
    return sha256.convert(bytes).toString().substring(0, 32);
  }

  String _cleanMerchant(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^(?:UPI|VPA|POS|ECOM|DEBIT|CREDIT|ATM)\s*[-/:]?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(?:on|ref|txn|val|avl|bal)\b.*$', caseSensitive: false), '')
        .trim();

    if (cleaned.isEmpty) return raw.trim();

    return cleaned
        .split(' ')
        .map((w) =>
            w.isNotEmpty ? w[0].toUpperCase() + w.substring(1).toLowerCase() : w)
        .join(' ');
  }

  String _cleanVpaMerchant(String vpa) {
    final lower = vpa.toLowerCase();
    if (lower.contains('blinkit')) return 'Blinkit';
    if (lower.contains('airbnb')) return 'Airbnb Homestays';
    if (lower.contains('innovativeretail')) return 'BigBasket / Innovative Retail';
    if (lower.contains('ncmc')) return 'Mumbai Metro NCMC';
    if (lower.contains('swiggy')) return 'Swiggy';
    if (lower.contains('zomato')) return 'Zomato';
    if (lower.contains('zepto')) return 'Zepto';
    if (lower.contains('amazon') || lower.contains('amzn')) return 'Amazon';
    if (lower.contains('flipkart')) return 'Flipkart';
    if (lower.contains('uber')) return 'Uber India';
    if (lower.contains('ola')) return 'Ola Cabs';
    if (lower.contains('rapido')) return 'Rapido';
    if (lower.contains('paytmqr')) return 'Paytm Merchant QR';
    if (lower.contains('gpay-')) return 'GPay Merchant';

    // Extract handle before @
    final parts = vpa.split('@');
    if (parts.isNotEmpty) {
      final handle = parts[0].replaceAll(RegExp(r'\d+$'), '');
      return _cleanMerchant(handle);
    }
    return _cleanMerchant(vpa);
  }

  int? _monthFromAbbr(String abbr) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,
      'may': 5, 'jun': 6, 'jul': 7, 'aug': 8,
      'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    return months[abbr.toLowerCase()];
  }
}
