// lib/core/services/sms_parser_service.dart

import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/transaction_model.dart';
import '../models/category_model.dart';
import '../models/merchant_rule_model.dart';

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

  ParsedSmsResult({
    this.amount,
    this.type,
    this.merchant,
    this.accountLast4,
    this.date,
    required this.hash,
    this.isFinancial = false,
    this.availableBalance,
    this.needsReview = false,
  });
}

class SmsBillAlert {
  final String title;
  final double amount;
  final DateTime dueDate;
  final String type; // 'credit_card' | 'sip' | 'bill'

  SmsBillAlert({
    required this.title,
    required this.amount,
    required this.dueDate,
    required this.type,
  });
}

class SmsParserService {
  // ─────────────────────────────────────────────────────────────────────────
  // 1. HARD REJECTION PATTERNS (Anti-Spam, OTP, Promo Credits, Mandates)
  // ─────────────────────────────────────────────────────────────────────────

  // Declined / Failed transactions
  static final _declinedRe = RegExp(
    r'\b(?:insufficient funds|insufficient balance|insufficient avl|transaction declined|payment declined|'
    r'transaction failed|payment failed|transaction unsuccessful|could not be processed|failed due to|'
    r'declined due to|your request could not|declined at|txn failed|reversal initiated|amount will be reversed)\b',
    caseSensitive: false,
  );

  // Marketing points, loyalty cash, mandates, loan pre-approvals, OTPs, telecom recharge promos, collect requests, broker reports
  static final _promoCreditOrMandateRe = RegExp(
    r'(?:\b(?:loyalty\s+account|bonus\s+points|points\s*=\s*(?:rs\.?|inr|₹)|'
    r'redeem\s+(?:on|for)\s+(?:rs\.?|inr|₹)|validity\s*:\s*(?:ends|till|\d+)|'
    r'expires?\s+(?:today|tomorrow|soon|in\s+\d+|on\s+\d+)|'
    r'order\s+now\s+before\s+it\s+expires|cliq\s+cash|hcash|wallet\s+balance\s+is\s+low|'
    r'offer\s+can\s+unlock|unlock\s+up\s+to|pre-approved\s+limit|check\s+free\s+and\s+visit|'
    r'successfully\s+created\s+a\s+mandate|successfully\s+revoked\s+a\s+mandate|'
    r'mandate\s+on\s+[a-zA-Z0-9\s]+for\s+a\s+frequency|frequency\s+of\s+aspresented|'
    r'verification\s+code|authentication\s+code|one\s+time\s+password|login\s+otp|'
    r'failed\s+login\s+attempt|security\s+alert|consent\s+to\s+issue|'
    r'portfolio\s+update|current\s+value\s*:\s*(?:rs\.?|inr|₹)|total\s+returns\s*:\s*(?:rs\.?|inr|₹)|'
    r'refund\s+will\s+be\s+initiated|refund\s+of\s+[\d\.]+\s+neucoin|'
    r'recharge\s+(?:now\s+)?(?:with|jio|airtel|vi)|plan\s+(?:expires?\s+soon|is\s+expiring)|'
    r'unlimited\s+5g|has\s+requested\s+money|on\s+approving\s+the\s+request|requested\s+money\s+from\s+you|'
    r'reported\s+your\s+fund\s+bal|securities\s+bal\s+0|broker-bse|broker-nse)\b|'
    r'रिचार्ज\s+करें|प्लान\s+जल्द\s+ही\s+समाप्त|अनलिमिटेड\s+5G)',
    caseSensitive: false,
  );

  static final _phoneSenderRe = RegExp(r'^(?:\+?91)?[6-9]\d{9}$');

  // Official Indian Telecom Bank / Fintech DLT Sender Headers
  static final _financialSenderRe = RegExp(
    r'^(?:[A-Za-z]{2}-)?'
    r'(?:BOBSMS|BOBTXN|BOB|HDFCBK|SBIINB|SBIBNK|SBIUPI|ICICIB|ICICIT|AXISBK|KOTAKB|YESBK|IDFCBK|IDFCFB|AUBK|'
    r'INDUSB|PNBSMS|BOIIND|CANBNK|UNIONB|IOBSMS|CENTBK|SYNDBK|PAYTMB|AIRTEL|JIOPAY|'
    r'GPAY|PAYTM|PHONEPE|BHIMUPI|NSDLPB|FREECRG|AMZNPAY|ATMSBI|FEDERAL|RBLBNK|'
    r'SBICRD|HDFCCRD|ICICRD|AXISCRD|KOTKBK|INDBNK|BANDHAN|UCOBNK|MAHABK|'
    r'CSFB|BARODAB|CORPBK|DENABNK|VIJBNK|ALBANK|OABANK|CRED|ONECRD|'
    r'SLICEC|UNICRD|MOBIKW|SLICEP|FIACNT|JUPITR|NSPAY|SWIGGY|ZOMATO|IRSMSa|IRSMSA|'
    r'IPPB|UJJIVN|ESAF|JSFB|NAVIPY|EPFOHO)',
    caseSensitive: false,
  );

  // ─────────────────────────────────────────────────────────────────────────
  // 2. GRAMMAR-BASED POSITIONAL TOKENS & PREPOSITIONS
  // ─────────────────────────────────────────────────────────────────────────

  static final _amountRe = RegExp(
    r'(?:Rs\.?|INR|₹|loaded with|debited by|credited by)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _hasAmountRe = RegExp(
    r'(?:Rs\.?|INR|₹|loaded with|debited by|credited by)\s*[\d,]+',
    caseSensitive: false,
  );

  static final _completedDebitRe = RegExp(
    r'\b(?:has been debited|is debited|was debited|debited from|debited to|'
    r'spent on|spent at|spent using|paid at|payment (?:of|done|made|successful)|'
    r'purchase of|purchase at|charged to|auto-debited|auto debit|emi deducted|'
    r'withdrawn from|cash withdrawal|cash removed|emi of|emi debited|'
    r'autopay deducted|standing instruction|si deducted|Dr\. from|Dr from|Dr\.)\b',
    caseSensitive: false,
  );

  static final _completedCreditRe = RegExp(
    r'\b(?:has been credited|is credited|was credited|credited to your|credited to a\/c|'
    r'credited to acct|credited with|received from|transferred to your|'
    r'refund credited|refund of|salary credited|neft credited|imps credited|'
    r'upi credited|money received|amount received|Cr\. to|Cr to|Cr\.)\b',
    caseSensitive: false,
  );

  static final _debitVerbRe = RegExp(
    r'\b(?:debited|debit|spent|paid|withdrawn|purchase|deducted|charged|payment of|sent|transferred out|cash withdrawal|used at|paid to|sent to|Dr\.|Dr|loaded with|autopay|debited for)\b',
    caseSensitive: false,
  );

  static final _creditVerbRe = RegExp(
    r'\b(?:credited|credit(?:ed)?\s+(?:to|with|from|in)|received|refund|deposited|added\s+to|reward(?:s)?\s+(?:credited|received)|reversal|transferred\s+to\s+your|salary|stipend|dividend|Credited to|credited with|Cr\.|Cr)\b',
    caseSensitive: false,
  );

  static final _accountRe = RegExp(
    r'(?:A\/C|A\/c|Ac|acct|account(?:\s+no\.?)?(?:\s+ending)?|(?:debit|credit)\s+card|card(?:\s+ending|\s+no\.?)?)[:\s]*(?:[Xx•\*\.\-]{0,10})(\d{3,4})'
    r'|(?:(?:••|\*{2,4}|XX+))(\d{3,4})',
    caseSensitive: false,
  );

  static final _accountFallbackRe = RegExp(
    r'[Xx•\*]{2,}\s*(\d{3,4})(?!\d)',
  );

  static final _refIdExtractorRe = RegExp(
    r'(?:Ref(?:\s*No\.?|erence)?[:\s\.]*|UPI\s*Ref(?:\s*No\.?)?[:\s\.]*|UTR\s*[:\s]*|Txn(?:\s*ID|\s*No\.?)?[:\s]*|Auth(?:\s*Code)?[:\s]*|RRN\s*[:\s]*|to:UPI\/|thru\s+UPI\/|UPI\/)\s*([0-9A-Za-z]{4,25})',
    caseSensitive: false,
  );

  static final _txnRefScoreRe = RegExp(
    r'\b(?:UPI Ref(?:erence)?(?:\s*No\.?)?\s*[:\s]?[0-9A-Z]{6,}|'
    r'Ref(?:erence)?\s*(?:No\.?|#)?\s*[:\s]?[0-9A-Z]{6,}|'
    r'Txn\s*(?:ID|No\.?|#)?\s*[:\s]?[0-9A-Z]{6,}|'
    r'Auth(?:orisation)?\s*(?:Code|No\.?)?\s*[:\s]?[0-9A-Z]{4,}|'
    r'IMPS\s*Ref|NEFT\s*UTR|RTGS\s*UTR)\b',
    caseSensitive: false,
  );

  static final _avlBalRe = RegExp(
    r'(?:AvlBal|Avlbl Amt|Avlbal Amt|Available balance|Total Bal|Avl Bal|Available Balance|Bal|Available Balance Rs\.?|Net Bal|Closing Bal|Avl\.?Bal|Avl bal|lien amount)[:\s]*(?:is\s*)?(?:Rs\.?|INR|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  // Negative marketing & promo filters
  static final _conditionalAmountRe = RegExp(
    r'\b(?:on\s+(?:spends?|orders?|purchases?|transactions?|recharge)\s+(?:of\s+)?(?:above|over|more\s+than|upto|up\s+to|min(?:imum)?|worth|above\s+rs|of\s+rs)?|'
    r'on\s+(?:minimum|min\.?)\s+(?:spends?|orders?|purchases?|transactions?)|'
    r'minimum\s+(?:spends?|orders?|purchases?|transaction|recharge)\s+of|'
    r'min\.?\s+(?:spends?|orders?|purchases?)|'
    r'spend\s+(?:rs\.?\s*)?[\d,]+\s+(?:or more|and above|to get|to earn|to avail)|'
    r'transactions?\s+(?:above|of|worth)\s+(?:rs\.?)?[\d,]+)\b',
    caseSensitive: false,
  );

  static final _promoTriggerRe = RegExp(
    r'\b(?:offer|discount|cashback\s+of\s+(?:up\s+to|upto|flat)|'
    r'get\s+(?:rs\.?|inr|₹)?\s*[\d,]+(?:\.\d{1,2})?\s*(?:cashback|off|back|bonus|reward|voucher)|'
    r'earn\s+(?:rs\.?|inr|₹|upto|up\s+to)?\s*[\d,]*\s*(?:cashback|reward|points?|bonus)|'
    r'win\s+(?:rs\.?|inr|₹)?\s*[\d,]+|'
    r'flat\s+(?:[\d]+%|rs\.?\s*[\d,]+)\s+(?:off|cashback|discount)|'
    r'(?:[\d]+%|up\s+to\s+[\d]+%)\s+(?:off|cashback|discount)|'
    r'avail\s+(?:now|today|offer|cashback|discount)|'
    r'exclusive\s+offer|special\s+offer|limited\s+(?:time|period|offer)|'
    r'hurry|today\s+only|last\s+(?:chance|day)|expires?\s+(?:in|on|at|today)|'
    r'valid\s+(?:till|until|upto|through)|validity|'
    r'voucher\s+code|coupon\s+code|promo\s+code|use\s+code|'
    r'pre-approved|pre\s+approved|you\s+(?:are\s+)?(?:pre-)?approved|'
    r'loan\s+(?:offer|approved|eligible)|'
    r'upgrade\s+(?:now|your|to)|'
    r'congratulations?|congrats\b|winner|won\b|prize|lucky|'
    r'rummy|poker|fantasy|dream11|ludo|cricket\s+league|'
    r'click\s+(?:here|now|to)|tap\s+(?:here|to)|'
    r'download\s+(?:now|app|the)|install\s+(?:app|now)|'
    r'subscribe\s+(?:now|to)|renewal\s+(?:offer|discount))\b',
    caseSensitive: false,
  );

  static final _futureCreditRe = RegExp(
    r'\b(?:will\s+be\s+(?:credited|added|transferred|refunded|reversed|due)|'
    r'shall\s+be\s+(?:credited|added)|'
    r'to\s+be\s+credited|'
    r'(?:payment|amount|total)\s+(?:due|outstanding|payable)\s+(?:is|of|on)|'
    r'minimum\s+(?:amount\s+)?due|total\s+outstanding|'
    r'(?:get|earn|receive|avail)\s+(?:rs\.?|inr|₹)?\s*[\d,]+(?:\.\d{1,2})?\s*(?:cashback|reward|bonus|back))\b',
    caseSensitive: false,
  );

  static final _billStatementRe = RegExp(
    r'\b(?:(?:pay|clear)\s+(?:now|before|by|today)\s+to\s+avoid|'
    r'to\s+avoid\s+(?:late\s+fee|interest|penalty|charges)|'
    r'interest\s+(?:charges?|will\s+be|may\s+be)|'
    r'total\s+amount\s+due|outstanding\s+(?:amount|balance|dues?)|'
    r'bill\s+(?:statement|summary|generated|for\s+the\s+period)|'
    r'statement\s+(?:generated|for|of)|'
    r'due\s+(?:amount|date|on|by)\s+(?:is|:)?\s*(?:Rs\.?|INR|₹)?\s*[\d,]+|'
    r'your\s+(?:credit\s+card\s+)?(?:bill|statement|dues?)\s+(?:of|for|is))\b',
    caseSensitive: false,
  );

  // Preposition Delimiters (ordered by specificity)
  static final _grammarPrepositions = [
    RegExp(r'\bCr\.\s+to\b', caseSensitive: false),
    RegExp(r'\bcredited\s+to\b', caseSensitive: false),
    RegExp(r'\bby\s+(?=[A-Za-z])', caseSensitive: false),
    RegExp(r'\bDr\.\s+to\b', caseSensitive: false),
    RegExp(r'\bdebited\s+to\b', caseSensitive: false),
    RegExp(r'\btransferred\s+to\b', caseSensitive: false),
    RegExp(r'\btransfer\s+to\b', caseSensitive: false),
    RegExp(r'\btrf\s+to\b', caseSensitive: false),
    RegExp(r'\bpaid\s+to\b', caseSensitive: false),
    RegExp(r'\bspent\s+on\b', caseSensitive: false),
    RegExp(r'\bspent\s+at\b', caseSensitive: false),
    RegExp(r'\binfo:\s*', caseSensitive: false),
    RegExp(r'\bVPA\s+', caseSensitive: false),
    RegExp(r'to:UPI\/', caseSensitive: false),
    RegExp(r'thru\s+UPI\/', caseSensitive: false),
    RegExp(r'\bat\s+', caseSensitive: false),
    RegExp(r'\bto\s+', caseSensitive: false),
    RegExp(r'\bfrom\s+', caseSensitive: false),
  ];

  static final _grammarTerminators = [
    RegExp(r'\s+Ref(?:\s*No\.?|:|\s*:)', caseSensitive: false),
    RegExp(r'\s+UPI\s+Ref', caseSensitive: false),
    RegExp(r'\s+RRN', caseSensitive: false),
    RegExp(r'\s+UTR', caseSensitive: false),
    RegExp(r'\s+AvlBal', caseSensitive: false),
    RegExp(r'\s+Total\s+Bal', caseSensitive: false),
    RegExp(r'\s+Avl\s+Bal', caseSensitive: false),
    RegExp(r'\s+Bal(?:ance)?', caseSensitive: false),
    RegExp(r'\s+Not\s+you\?', caseSensitive: false),
    RegExp(r'\s+Txn\s+ID', caseSensitive: false),
    RegExp(r'\s+on\s+\d{1,2}[-/]\d{1,2}', caseSensitive: false),
    RegExp(r'\s+on\s+\d{1,2}\s+[A-Za-z]{3}', caseSensitive: false),
    RegExp(r'\s+Call\s+1800', caseSensitive: false),
    RegExp(r'\s+using\s+', caseSensitive: false),
    RegExp(r'\s+via\s+', caseSensitive: false),
    RegExp(r'\s+a\/c\b', caseSensitive: false),
    RegExp(r'\.$'),
  ];

  static final _invalidMerchantRe = RegExp(
    r'^(?:[\d,\.]+|Rs\.?|INR|₹|UPI|VPA|POS|ECOM|DEBIT|CREDIT|ATM|CARD|NULL|NA|N\/A|NIL|IMPS|NEFT|RTGS|REF|TXN|DR|CR|ACH|SI|YOU|CUSTOMER|USER|CALL|BANK|BOB|SBI|HDFC|ICICI|AXIS|BOBSMS|SBIBNK)$',
    caseSensitive: false,
  );

  // ─────────────────────────────────────────────────────────────────────────
  // 3. MAIN PARSER ENTRY POINT
  // ─────────────────────────────────────────────────────────────────────────

  ParsedSmsResult parse(
    String body, {
    String? sender,
    DateTime? smsDate,
    List<MerchantRuleModel>? userRules,
  }) {
    if (!isFinancialSms(body, sender: sender)) {
      final hash = _buildHash(body, sender: sender, date: smsDate);
      return ParsedSmsResult(hash: hash, isFinancial: false);
    }

    final amount = extractAmount(body);
    if (amount == null || amount <= 0) {
      final hash = _buildHash(body, sender: sender, date: smsDate);
      return ParsedSmsResult(hash: hash, isFinancial: false);
    }

    final type = extractType(body);
    final account = extractAccount(body);
    final date = extractDate(body) ?? smsDate ?? DateTime.now();
    final avlBal = extractAvailableBalance(body);
    final refId = extractReferenceId(body);

    // 1. Check user custom rules first (Highest priority on-device learning)
    String? merchant;
    if (userRules != null && userRules.isNotEmpty) {
      final lowerBody = body.toLowerCase();
      for (final rule in userRules) {
        if (lowerBody.contains(rule.pattern.toLowerCase())) {
          merchant = rule.merchantName;
          break;
        }
      }
    }

    // 2. Positional Slot Extraction
    merchant ??= extractMerchant(body, sender: sender);

    final hash = _buildHash(
      body,
      sender: sender,
      date: date,
      amount: amount,
      type: type,
      account: account,
      refId: refId,
    );

    final needsReview = merchant == null ||
        merchant.trim().isEmpty ||
        merchant.toLowerCase() == 'other expense' ||
        merchant.toLowerCase() == 'bank transfer';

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

  String? extractReferenceId(String body) {
    final match = _refIdExtractorRe.firstMatch(body);
    return match?.group(1);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 4. HEURISTIC INTENT FILTER & ANTI-SPAM DEFENSE
  // ─────────────────────────────────────────────────────────────────────────

  bool isFinancialSms(String body, {String? sender}) {
    if (sender != null && _phoneSenderRe.hasMatch(sender.trim())) return false;
    if (_declinedRe.hasMatch(body)) return false;
    if (_promoCreditOrMandateRe.hasMatch(body)) return false;

    // Reject explicit promos and conditional marketing
    if (_conditionalAmountRe.hasMatch(body)) return false;
    if (_promoTriggerRe.hasMatch(body)) return false;
    if (_futureCreditRe.hasMatch(body)) return false;
    if (_billStatementRe.hasMatch(body)) return false;

    final isOfficialSender = sender != null && _financialSenderRe.hasMatch(sender.trim());

    if (!_hasAmountRe.hasMatch(body)) return false;

    final score = _contextScore(body, isOfficialSender: isOfficialSender);
    return score >= (isOfficialSender ? 1 : 20);
  }

  int _contextScore(String body, {bool isOfficialSender = false}) {
    int score = 0;

    if (_completedDebitRe.hasMatch(body)) score += 50;
    if (_completedCreditRe.hasMatch(body)) score += 50;
    if (_txnRefScoreRe.hasMatch(body)) score += 30;
    if (_avlBalRe.hasMatch(body)) score += 25;
    if (_accountRe.hasMatch(body) || _accountFallbackRe.hasMatch(body)) score += 20;
    if (isOfficialSender) score += 15;
    if (_debitVerbRe.hasMatch(body)) score += 10;
    if (_creditVerbRe.hasMatch(body)) score += 10;

    return score;
  }

  double? extractAmount(String body) {
    final match = _amountRe.firstMatch(body);
    if (match == null) return null;
    final raw = match.group(1)!.replaceAll(',', '');
    return double.tryParse(raw);
  }

  String extractType(String body) {
    if (body.contains('Dr.') || body.contains('Dr from') || body.contains('debited') || body.contains('spent') || body.contains('withdrawn') || body.contains('loaded with')) {
      if (body.contains('Credited to') || body.contains('credited with') || (body.contains('Cr. to') && !body.contains('Dr.'))) {
        return 'credit';
      }
      return 'debit';
    }
    if (body.contains('Credited') || body.contains('credited') || body.contains('Cr. to') || body.contains('refund') || body.contains('salary')) {
      return 'credit';
    }
    final debitScore = _debitVerbRe.allMatches(body).length;
    final creditScore = _creditVerbRe.allMatches(body).length;
    if (creditScore > debitScore) return 'credit';
    return 'debit';
  }

  String? extractAccount(String body) {
    final match = _accountRe.firstMatch(body);
    if (match != null) {
      return match.group(1) ?? match.group(2);
    }
    final fb = _accountFallbackRe.firstMatch(body);
    return fb?.group(1);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 5. GRAMMAR BOUNDED MERCHANT SLOT EXTRACTOR
  // ─────────────────────────────────────────────────────────────────────────

  String? extractMerchant(String body, {String? sender}) {
    final lowerBody = body.toLowerCase();

    // Specific well-known entity checks
    if (lowerBody.contains('mumbai metro') || lowerBody.contains('metro-3') || lowerBody.contains('ncmc')) {
      return 'Mumbai Metro Card';
    }
    if (lowerBody.contains('atm') || lowerBody.contains('withdrawn')) {
      final atmMatch = RegExp(r"\b(?:WDL-ATM|ATM WDL|ATM|ATM TID)\s*[-:]?\s*([A-Za-z0-9 .&\-']{2,30})", caseSensitive: false).firstMatch(body);
      if (atmMatch != null) {
        final loc = atmMatch.group(1)?.trim();
        if (loc != null && loc.isNotEmpty) {
          final clean = _cleanMerchant(loc);
          if (clean.isNotEmpty && clean.toLowerCase() != 'tid') {
            return 'ATM Cash ($clean)';
          }
        }
      }
      return 'ATM Cash Withdrawal';
    }
    if (lowerBody.contains('epfo') || lowerBody.contains('passbook balance')) {
      return 'EPFO Provident Fund';
    }
    if (lowerBody.contains('irctc') || lowerBody.contains('uts on mobile') || lowerBody.contains('rwallet') || lowerBody.contains('indian railway')) {
      return 'Indian Railway (UTS)';
    }

    // NEFT / IMPS specific extraction
    if (lowerBody.contains('thru neft') || lowerBody.contains('neft utr')) {
      final byMatch = RegExp(r'\bby\s+([A-Za-z0-9 .&\-]{2,40}?)(?:\s*(?:\.|\,|\;|\bTotal\b|\bAvlBal\b|\bAvlbl\b))', caseSensitive: false).firstMatch(body);
      if (byMatch != null) {
        final raw = byMatch.group(1)?.trim();
        if (raw != null && raw.isNotEmpty) {
          return _cleanMerchant(raw);
        }
      }
    }

    // Positional Grammar Slot Filling: Find string between Preposition and Terminator
    for (final prepRe in _grammarPrepositions) {
      final prepMatch = prepRe.firstMatch(body);
      if (prepMatch != null) {
        final startPos = prepMatch.end;
        final remainder = body.substring(startPos);

        int closestTermPos = remainder.length;
        for (final termRe in _grammarTerminators) {
          final termMatch = termRe.firstMatch(remainder);
          if (termMatch != null && termMatch.start < closestTermPos) {
            closestTermPos = termMatch.start;
          }
        }

        var candidate = remainder.substring(0, closestTermPos).trim();
        candidate = candidate.replaceAll(RegExp(r'[\.\-_@,;:|/]+$'), '').replaceAll(RegExp(r'^[\.\-_@,;:|/]+'), '').trim();

        if (candidate.isNotEmpty && candidate.length > 1 && !_invalidMerchantRe.hasMatch(candidate)) {
          if (candidate.contains('@') || candidate.startsWith('paytmqr') || candidate.startsWith('q')) {
            return _cleanVpaMerchant(candidate);
          }
          return _cleanMerchant(candidate);
        }
      }
    }

    // Bank-specific credit context fallbacks
    if (lowerBody.contains('credited with inr') && lowerBody.contains('bob upi user')) {
      return 'UPI Inward Credit';
    }
    if (lowerBody.contains('from:dep-neft') || lowerBody.contains('thru neft') || lowerBody.contains('neft')) {
      return 'NEFT Inward Credit';
    }

    // Sender-based fallback
    if (sender != null) {
      final upSender = sender.toUpperCase();
      if (upSender.contains('SWIGGY')) return 'Swiggy';
      if (upSender.contains('ZEPTO')) return 'Zepto';
      if (upSender.contains('ZOMATO')) return 'Zomato';
      if (upSender.contains('BLINKIT')) return 'Blinkit';
      if (upSender.contains('AMAZON') || upSender.contains('AMZNPAY')) return 'Amazon';
      if (upSender.contains('FLIPKART')) return 'Flipkart';
      if (upSender.contains('MYNTRA')) return 'Myntra';
      if (upSender.contains('AJIO')) return 'AJIO';
      if (upSender.contains('UBER')) return 'Uber';
      if (upSender.contains('OLA')) return 'Ola';
      if (upSender.contains('CRED')) return 'CRED';
    }

    return extractType(body) == 'credit' ? 'Inward Transfer' : 'Bank Transfer / UPI';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 6. ENTITY CLEANING & FORMATTING
  // ─────────────────────────────────────────────────────────────────────────

  String _cleanMerchant(String raw) {
    var cleaned = raw
        .replaceAll(RegExp(r'^(VPA|UPI|POS|ECOM|INF|NEFT|IMPS|RTGS|TRANSFER|TRF|BY|AT|TO|FROM)[\s\-_:/]+', caseSensitive: false), '')
        .replaceAll(RegExp(r'[\s\-_:/]+(VPA|UPI|POS|ECOM|REF|TXN|ID|NO)$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[\.\-_@,;:|/]+$'), '')
        .replaceAll(RegExp(r'^[\.\-_@,;:|/]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final lower = cleaned.toLowerCase();

    // Fast mappings
    if (lower.contains('blinkit')) return 'Blinkit';
    if (lower.contains('swiggy')) return 'Swiggy';
    if (lower.contains('zomato')) return 'Zomato';
    if (lower.contains('zepto')) return 'Zepto';
    if (lower.contains('bigbasket') || lower.contains('innovativeretail')) return 'BigBasket';
    if (lower.contains('airbnb')) return 'Airbnb Homestays';
    if (lower.contains('uber')) return 'Uber';
    if (lower.contains('ola') && !lower.contains('bolaare')) return 'Ola Cabs';
    if (lower.contains('rapido') || lower.contains('@rapl')) return 'Rapido';
    if (lower.contains('amazon') || lower.contains('amzn')) return 'Amazon';
    if (lower.contains('flipkart')) return 'Flipkart';
    if (lower.contains('myntra')) return 'Myntra';
    if (lower.contains('ajio')) return 'AJIO';
    if (lower.contains('cred')) return 'CRED';
    if (lower.contains('groww')) return 'Groww Invest';
    if (lower.contains('zerodha')) return 'Zerodha';

    // Capitalize words
    if (cleaned.length >= 3) {
      final words = cleaned.split(' ').map((w) {
        if (w.isEmpty) return '';
        if (w.length <= 2) return w.toUpperCase();
        return w[0].toUpperCase() + w.substring(1).toLowerCase();
      }).join(' ');
      return words.trim();
    }

    return cleaned;
  }

  String _cleanVpaMerchant(String vpa) {
    final cleanVpa = vpa
        .replaceAll(RegExp(r'[\.\-_@,;:|/]+$'), '')
        .replaceAll(RegExp(r'^[\.\-_@,;:|/]+'), '')
        .trim();

    final lower = cleanVpa.toLowerCase();

    // Well-known consumer apps
    if (lower.contains('blinkit')) return 'Blinkit';
    if (lower.contains('airbnb')) return 'Airbnb Homestays';
    if (lower.contains('swiggy')) return 'Swiggy';
    if (lower.contains('zomato')) return 'Zomato';
    if (lower.contains('zepto')) return 'Zepto';
    if (lower.contains('innovativeretail') || lower.contains('bigbasket')) return 'BigBasket';
    if (lower.contains('uber')) return 'Uber';
    if (lower.contains('ola') && !lower.contains('bolaare')) return 'Ola Cabs';

    if (lower.contains('paytmqr') || (lower.contains('@pty') && !lower.contains('@ptaxis'))) {
      return 'Paytm Merchant (QR)';
    }
    if (lower.contains('bharatpe') || lower.contains('@unitype')) {
      return 'BharatPe Merchant (QR)';
    }
    if ((lower.contains('@ybl') || lower.contains('@ibl') || lower.contains('@axl')) &&
        (lower.contains('qr') || RegExp(r'q\d{6,}').hasMatch(lower))) {
      return 'PhonePe Merchant (QR)';
    }
    if (lower.contains('@okbizaxis') || lower.contains('gpay-')) {
      return 'Google Pay Merchant';
    }
    if (lower.contains('rapl') || lower.contains('rapido')) {
      final phoneMatch = RegExp(r'^(\d{6,12})@').firstMatch(cleanVpa);
      if (phoneMatch != null) {
        final digits = phoneMatch.group(1)!;
        final last4 = digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
        return 'Rapido (••$last4)';
      }
      return 'Rapido';
    }
    if (lower.contains('ncmc') || lower.contains('metro')) {
      return 'Mumbai Metro / NCMC';
    }

    // Phone number VPA e.g. 7016914293@ptaxis -> UPI (••4293)
    final phoneMatch = RegExp(r'^(\d{6,12})@').firstMatch(cleanVpa);
    if (phoneMatch != null) {
      final digits = phoneMatch.group(1)!;
      final last4 = digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
      return 'UPI (••$last4)';
    }

    // Person VPA e.g. nishanshaw14-2@okaxis -> Nishan Shaw
    final parts = cleanVpa.split('@');
    if (parts.isNotEmpty) {
      final handle = parts[0];
      final words = handle.replaceAll(RegExp(r'[\d\-_.]+'), ' ').trim();
      if (words.isNotEmpty && words.length >= 3) {
        return words.split(' ').map((w) {
          if (w.isEmpty) return '';
          return w[0].toUpperCase() + w.substring(1).toLowerCase();
        }).join(' ').trim();
      }
    }

    return _cleanMerchant(cleanVpa);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 7. DATE & TIMESTAMP PARSER
  // ─────────────────────────────────────────────────────────────────────────

  static final _timeRe = RegExp(r'\b(\d{1,2}):(\d{2})(?::(\d{2}))?\b');
  static final _dateDmyRe = RegExp(r'\b(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{2,4})\b');
  static final _dateMonthRe = RegExp(
    r'\b(\d{1,2})[\s\-]'
    r'(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)'
    r'[\s\-](\d{2,4})\b',
    caseSensitive: false,
  );

  DateTime? extractDate(String body) {
    int? hour, minute, second;
    final timeMatch = _timeRe.firstMatch(body);
    if (timeMatch != null) {
      hour = int.tryParse(timeMatch.group(1)!);
      minute = int.tryParse(timeMatch.group(2)!);
      second = int.tryParse(timeMatch.group(3) ?? '0');
      if (hour != null && (hour > 23 || hour < 0)) hour = null;
      if (minute != null && (minute > 59 || minute < 0)) minute = null;
    }

    final mMatch = _dateMonthRe.firstMatch(body);
    if (mMatch != null) {
      final day = int.tryParse(mMatch.group(1)!);
      final month = _monthFromAbbr(mMatch.group(2)!);
      final yearRaw = int.tryParse(mMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null) {
        return DateTime(year, month, day, hour ?? 0, minute ?? 0, second ?? 0);
      }
    }

    final dMatch = _dateDmyRe.firstMatch(body);
    if (dMatch != null) {
      final day = int.tryParse(dMatch.group(1)!);
      final month = int.tryParse(dMatch.group(2)!);
      final yearRaw = int.tryParse(dMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null && month <= 12 && day <= 31) {
        return DateTime(year, month, day, hour ?? 0, minute ?? 0, second ?? 0);
      }
    }

    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 8. CATEGORY PREDICTOR ENGINE
  // ─────────────────────────────────────────────────────────────────────────

  int? matchCategory(
    String body,
    String? merchant,
    List<CategoryModel> categories, {
    List<MerchantRuleModel>? userRules,
  }) {
    if (userRules != null && userRules.isNotEmpty) {
      final lowerBody = body.toLowerCase();
      final lowerMerchant = (merchant ?? '').toLowerCase();
      for (final rule in userRules) {
        if (rule.categoryId != null &&
            (lowerBody.contains(rule.pattern.toLowerCase()) ||
                lowerMerchant.contains(rule.pattern.toLowerCase()))) {
          return rule.categoryId;
        }
      }
    }

    final haystack = '${merchant ?? ''} $body'.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

    if (haystack.contains('metro') || haystack.contains('ncmc') || haystack.contains('iruts') || haystack.contains('uts')) {
      final travelCat = _findCategoryByName(categories, 'Travel, Cabs & Stays');
      if (travelCat != null) return travelCat.id;
    }

    if (haystack.contains('atm') || haystack.contains('cash withdrawal') || haystack.contains('cash removed')) {
      final atmCat = _findCategoryByName(categories, 'ATM & Cash');
      if (atmCat != null) return atmCat.id;
    }

    if (haystack.contains('salary') || haystack.contains('stipend') || haystack.contains('payroll') || haystack.contains('dividend') || haystack.contains('pmvbry') || haystack.contains('neft utr')) {
      final salCat = _findCategoryByName(categories, 'Salary & Income');
      if (salCat != null) return salCat.id;
    }

    if (haystack.contains('groww') || haystack.contains('zerodha') || haystack.contains('mutual fund') || haystack.contains('sip') || haystack.contains('upstox') || haystack.contains('smallcase')) {
      final invCat = _findCategoryByName(categories, 'Investments & SIP');
      if (invCat != null) return invCat.id;
    }

    if (haystack.contains('zomato') || haystack.contains('swiggy') || haystack.contains('mcdonald') || haystack.contains('domino') || haystack.contains('kfc') || haystack.contains('burger') || haystack.contains('pizza')) {
      final foodCat = _findCategoryByName(categories, 'Food & Dining');
      if (foodCat != null) return foodCat.id;
    }

    if (haystack.contains('blinkit') || haystack.contains('zepto') || haystack.contains('bigbasket') || haystack.contains('grocery') || haystack.contains('supermarket')) {
      final grocCat = _findCategoryByName(categories, 'Quick Commerce & Groceries') ?? _findCategoryByName(categories, 'Groceries & Daily Essentials');
      if (grocCat != null) return grocCat.id;
    }

    if (haystack.contains('uber') || haystack.contains('ola') || haystack.contains('rapido') || haystack.contains('irctc') || haystack.contains('railway') || haystack.contains('makemytrip') || haystack.contains('goibibo') || haystack.contains('airbnb')) {
      final travelCat = _findCategoryByName(categories, 'Travel, Cabs & Stays');
      if (travelCat != null) return travelCat.id;
    }

    if (haystack.contains('amazon') || haystack.contains('flipkart') || haystack.contains('myntra') || haystack.contains('ajio') || haystack.contains('meesho') || haystack.contains('shopping') || haystack.contains('h&m') || haystack.contains('zara')) {
      final shopCat = _findCategoryByName(categories, 'Shopping & E-Commerce');
      if (shopCat != null) return shopCat.id;
    }

    final otherCat = _findCategoryByName(categories, 'Other & Miscellaneous');
    return otherCat?.id;
  }

  CategoryModel? _findCategoryByName(List<CategoryModel> categories, String name) {
    try {
      return categories.firstWhere((c) => c.name.toLowerCase() == name.toLowerCase());
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 9. DEDUPLICATION HASH GENERATOR
  // ─────────────────────────────────────────────────────────────────────────

  String _buildHash(
    String body, {
    String? sender,
    DateTime? date,
    double? amount,
    String? type,
    String? account,
    String? refId,
  }) {
    if (refId != null && refId.isNotEmpty && refId.length >= 4) {
      return sha256.convert(utf8.encode('RRN_${refId.trim().toUpperCase()}')).toString();
    }

    if (amount != null && type != null && date != null) {
      final secondPrecision = '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}_${date.hour.toString().padLeft(2, '0')}${date.minute.toString().padLeft(2, '0')}${date.second.toString().padLeft(2, '0')}';
      final acc = account ?? 'NOACC';
      return sha256.convert(utf8.encode('TXN_${amount.toStringAsFixed(2)}_${type}_${acc}_$secondPrecision')).toString();
    }

    return sha256.convert(utf8.encode(body.trim().toLowerCase())).toString();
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
