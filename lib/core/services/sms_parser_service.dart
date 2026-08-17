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
    r'(?:AvlBal|Avlbl Amt|Available balance|Total Bal|Avl Bal|Available Balance|Bal|Available Balance Rs\.?|Net Bal|Closing Bal|Avl\.?Bal|Avl bal|lien amount)[:\s]*(?:is\s*)?(?:Rs\.?|INR|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  // Declined / failed / reversal SMS filter – these are NOT real transactions
  static final _declinedRe = RegExp(
    r'\b(?:insufficient funds|insufficient balance|insufficient avl|transaction declined|payment declined|'
    r'transaction failed|payment failed|transaction unsuccessful|could not be processed|failed due to|'
    r'declined due to|your request could not|declined at|txn failed|reversal initiated|amount will be reversed)\b',
    caseSensitive: false,
  );

  // Merchant invalid words (digits-only, currency words, bank jargon)
  static final _invalidMerchantRe = RegExp(
    r'^(?:[\d,\.]+|Rs\.?|INR|₹|UPI|VPA|POS|ECOM|DEBIT|CREDIT|ATM|CARD|NULL|NA|N\/A|NIL|IMPS|NEFT|RTGS|REF|TXN|DR|CR|ACH|SI)$',
    caseSensitive: false,
  );

  // Debit signals (including Bank of Baroda "Dr." and "Dr. from")
  static final _debitRe = RegExp(
    r'\b(?:debited|debit|spent|paid|withdrawn|purchase|deducted|charged|'
    r'payment of|sent|transferred out|cash withdrawal|used at|paid to|sent to|Dr\.|Dr|loaded with|autopay|debited for)\b',
    caseSensitive: false,
  );

  // Credit signals — only VERBS, not nouns like "Credit Card"
  // Note: 'credit card' and 'credit limit' are excluded via word boundary context
  static final _creditRe = RegExp(
    r'\b(?:credited|credit(?:ed)?\s+(?:to|with|from|in)|received|refund|deposited|'
    r'added\s+to|reward(?:s)?\s+(?:credited|received)|reversal|transferred\s+to\s+your|salary|stipend|dividend|Credited to|credited with|Cr\.|Cr)\b',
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

  // Account / Card last 4 digits - expanded for Credit Cards, multiple banks, wallet accounts
  // Handles: A/C XXXXXX7059 | A/c ...7059 | Card XX8663 | card ending 8663 | Card ••8663
  //          account no. 5532 | Account ending 5532 | A/C no. 7105 | ••8180 | ****2147 | XXXX4618
  static final _accountRe = RegExp(
    r'(?:A\/C|A\/c|Ac|acct|account(?:\s+no\.?)?(?:\s+ending)?|(?:debit|credit)\s+card|card(?:\s+ending|\s+no\.?)?)[:\s]*(?:[Xx•\*\.\-]{0,10})(\d{4})'
    r'|(?:(?:••|\*{2,4}|XX+))(\d{4})',
    caseSensitive: false,
  );

  // Alternate simple 4-digit account extractor as fallback
  static final _accountFallbackRe = RegExp(
    r'[Xx•\*]{2,}\s*(\d{4})(?!\d)',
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

  // ─────────────────────────────────────────────────────────────────────────
  // CONTEXT-AWARE NLP ANTI-PROMO ENGINE
  // ─────────────────────────────────────────────────────────────────────────
  //
  // Problem: Promo SMS like "Get Rs.500 cashback on spends above Rs.2000"
  // contain amounts AND credit keywords → naive regex falsely accepts them.
  //
  // Solution: Score every SMS on ~30 contextual signals. A positive total
  // means "real transaction"; negative or zero means "promo / informational".

  // ── POSITIVE SIGNALS (real, completed transactions) ───────────────────────

  /// Past-tense completion verbs — the STRONGEST signal of a real transaction.
  /// "has been debited", "is debited", "was debited", "debited from your a/c"
  static final _completedDebitRe = RegExp(
    r'\b(?:has been debited|is debited|was debited|debited from|debited to|'
    r'spent on|spent at|spent using|paid at|payment (?:of|done|made|successful)|'
    r'purchase of|purchase at|charged to|auto-debited|auto debit|emi deducted|'
    r'withdrawn from|cash withdrawal|cash removed|emi of|emi debited|'
    r'autopay deducted|standing instruction|si deducted|Dr\. from|Dr from)\b',
    caseSensitive: false,
  );

  static final _completedCreditRe = RegExp(
    r'\b(?:has been credited|is credited|was credited|credited to your|credited to a\/c|'
    r'credited to acct|credited with|received from|transferred to your|'
    r'refund credited|refund of|salary credited|neft credited|imps credited|'
    r'upi credited|money received|amount received|Cr\. to|Cr to)\b',
    caseSensitive: false,
  );

  /// Bank/transaction reference IDs — extremely strong real-txn signal.
  static final _txnRefRe = RegExp(
    r'\b(?:UPI Ref(?:erence)?(?:\s*No\.?)?\s*[:\s]?[0-9A-Z]{6,}|'
    r'Ref(?:erence)?\s*(?:No\.?|#)?\s*[:\s]?[0-9A-Z]{6,}|'
    r'Txn\s*(?:ID|No\.?|#)?\s*[:\s]?[0-9A-Z]{6,}|'
    r'Auth(?:orisation)?\s*(?:Code|No\.?)?\s*[:\s]?[0-9A-Z]{4,}|'
    r'IMPS\s*Ref|NEFT\s*UTR|RTGS\s*UTR)\b',
    caseSensitive: false,
  );

  /// Available/closing balance update — only appears on real transaction confirmations.
  static final _balUpdateRe = RegExp(
    r'\b(?:Avl\.?\s*Bal|AvlBal|Available\s*Bal|Closing\s*Bal|Net\s*Bal|'
    r'Total\s*Bal|A\/c\s*Bal|Avl\s*Amt|Bal\s*(?:Rs\.?|INR|₹)?\s*[\d,]+)\b',
    caseSensitive: false,
  );

  // ── NEGATIVE SIGNALS (promotional / informational / conditional) ──────────

  /// Conditional amount phrases — the amount is a THRESHOLD, not a transaction.
  /// "on spends above Rs X", "on orders above Rs X", "minimum spend Rs X"
  static final _conditionalAmountRe = RegExp(
    r'\b(?:on\s+(?:spends?|orders?|purchases?|transactions?|recharge)\s+(?:of\s+)?(?:above|over|more\s+than|upto|up\s+to|min(?:imum)?|worth|above\s+rs|of\s+rs)?|'
    r'on\s+(?:minimum|min\.?)\s+(?:spends?|orders?|purchases?|transactions?)|'
    r'minimum\s+(?:spends?|orders?|purchases?|transaction|recharge)\s+of|'
    r'min\.?\s+(?:spends?|orders?|purchases?)|'
    r'spend\s+(?:rs\.?\s*)?[\d,]+\s+(?:or more|and above|to get|to earn|to avail)|'
    r'transactions?\s+(?:above|of|worth)\s+(?:rs\.?)?[\d,]+)\b',
    caseSensitive: false,
  );

  /// Offer / promotion trigger words.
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

  /// Future-tense credit promises — "Rs.500 will be credited" in promo context,
  /// OR informational payment-due notices that are NOT real debits.
  static final _futureCreditRe = RegExp(
    r'\b(?:will\s+be\s+(?:credited|added|transferred|refunded|reversed|due)|'
    r'shall\s+be\s+(?:credited|added)|'
    r'to\s+be\s+credited|'
    r'(?:payment|amount|total)\s+(?:due|outstanding|payable)\s+(?:is|of|on)|'
    r'minimum\s+(?:amount\s+)?due|total\s+outstanding|'
    r'(?:get|earn|receive|avail)\s+(?:rs\.?|inr|₹)?\s*[\d,]+(?:\.\d{1,2})?\s*(?:cashback|reward|bonus|back))\b',
    caseSensitive: false,
  );


  /// Billing statement patterns — definitively informational, NOT a transaction.
  /// "payment due", "to avoid interest", "pay now before", "statement for",
  /// "total amount due", "outstanding balance"
  static final _billStatementRe = RegExp(
    r'\\b(?:(?:pay|clear)\\s+(?:now|before|by|today)\\s+to\\s+avoid|'
    r'to\\s+avoid\\s+(?:late\\s+fee|interest|penalty|charges)|'
    r'interest\\s+(?:charges?|will\\s+be|may\\s+be)|'
    r'total\\s+amount\\s+due|outstanding\\s+(?:amount|balance|dues?)|'
    r'bill\\s+(?:statement|summary|generated|for\\s+the\\s+period)|'
    r'statement\\s+(?:generated|for|of)|'
    r'due\\s+(?:amount|date|on|by)\\s+(?:is|:)?\\s*(?:Rs\\.?|INR|₹)?\\s*[\\d,]+|'
    r'your\\s+(?:credit\\s+card\\s+)?(?:bill|statement|dues?)\\s+(?:of|for|is))\\b',
    caseSensitive: false,
  );

  /// URL / link signals — real bank SMS almost never contain clickable links.
  static final _urlRe = RegExp(
    r'(?:https?:\/\/|bit\.ly\/|tinyurl\.com|t\.co\/|goo\.gl\/|'
    r'onelink\.to|pg\.app|app\.link|adj\.st|\.link\b|'
    r'[a-z0-9\-]+\.(?:page|site|info|online|store|shop)\/)',
    caseSensitive: false,
  );

  /// Reward / points language — "earned 250 reward points", "10X points".
  static final _rewardPointsRe = RegExp(
    r'\b(?:reward\s+points?|cashback\s+points?|bonus\s+points?|loyalty\s+points?|'
    r'[\d]+[xX]\s+(?:points?|rewards?)|points?\s+(?:earned|credited|added|redeemed)|'
    r'miles?\s+(?:earned|credited)|voucher\s+(?:worth|of)|'
    r'scratch\s+(?:card|now)|spin\s+(?:and\s+win|now|the\s+wheel))\b',
    caseSensitive: false,
  );

  /// Generic marketing broadcast language.
  static final _broadcastRe = RegExp(
    r'\b(?:dear\s+(?:customer|valued|member|user)\s*,?\s*'
    r'(?:we\s+(?:are\s+)?(?:pleased|happy|excited|delighted|glad)|'
    r'(?:enjoy|avail|explore|discover|check\s+out))|'
    r'as\s+a\s+(?:valued|loyal|special|preferred)\s+(?:customer|member)|'
    r'exclusively\s+for\s+you|'
    r'based\s+on\s+your\s+(?:spend|usage|profile|history)|'
    r'you\s+(?:can|may|are)\s+(?:now\s+)?(?:avail|enjoy|use|access|get|earn|win))\b',
    caseSensitive: false,
  );

  // Anti-Spam bait for non-official senders (kept for backward compat)
  static final _spamBaitRe = RegExp(
    r'\b(?:claim|bonus|congrats|congratulations|winner|rummy|poker|dream11|'
    r'spin|expires in|apply now|pre-approved loan|loan approved|cashback of up to|'
    r'win up to|limited time offer|click here|tap here|http:\/\/|https:\/\/|bit\.ly|t\.co|\.link)\b',
    caseSensitive: false,
  );

  // Personal Mobile Number Sender Regex
  static final _phoneSenderRe = RegExp(r'^(?:\+?91)?[6-9]\d{9}$');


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

  /// Core decision gate. Returns true only when the SMS describes a REAL,
  /// COMPLETED financial transaction — not a promo, offer, OTP, or info SMS.
  bool isFinancialSms(String body, {String? sender}) {
    // ── Hard rejects (always false, no scoring needed) ─────────────────────
    if (sender != null && _phoneSenderRe.hasMatch(sender.trim())) return false;
    if (_declinedRe.hasMatch(body)) return false;

    final isOfficialSender = sender != null && _financialSenderRe.hasMatch(sender.trim());

    // Non-official sender + spam bait → instant reject
    if (!isOfficialSender && _spamBaitRe.hasMatch(body)) return false;

    // Must have an amount to be a transaction at all
    if (!_hasAmountRe.hasMatch(body)) return false;

    // ── Context scoring ────────────────────────────────────────────────────
    final score = _contextScore(body, isOfficialSender: isOfficialSender);

    // For official bank senders we are more lenient (threshold = 0);
    // for unknown senders we require a stronger positive signal (threshold = 20).
    return score >= (isOfficialSender ? 1 : 20);
  }

  /// Returns a contextual confidence score.
  /// > 0  → likely a real transaction
  /// <= 0 → likely promotional / informational
  int _contextScore(String body, {bool isOfficialSender = false}) {
    int score = 0;

    // ── STRONG POSITIVE signals ────────────────────────────────────────────

    // Completed debit verb ("debited from", "spent on") → +50
    if (_completedDebitRe.hasMatch(body)) score += 50;

    // Completed credit verb ("credited to", "salary credited") → +50
    if (_completedCreditRe.hasMatch(body)) score += 50;

    // Transaction reference ID present → +30
    if (_txnRefRe.hasMatch(body)) score += 30;

    // Balance update in same SMS → +25 (only appears in real bank confirmations)
    if (_balUpdateRe.hasMatch(body)) score += 25;

    // Account number / card ending present → +20
    if (_accountRe.hasMatch(body) || _accountFallbackRe.hasMatch(body)) score += 20;

    // Official sender bonus → +15
    if (isOfficialSender) score += 15;

    // Generic debit/credit keyword (weaker, but still positive) → +10
    if (_debitRe.hasMatch(body)) score += 10;
    if (_creditRe.hasMatch(body)) score += 10;

    // ── STRONG NEGATIVE signals ────────────────────────────────────────────

    // Conditional amount phrase ("on spends above Rs X") → -60
    // This is the #1 false-positive source for promo SMS
    if (_conditionalAmountRe.hasMatch(body)) score -= 60;

    // Promo trigger words ("Get cashback", "Flat 20% off", "Earn reward") → -50
    if (_promoTriggerRe.hasMatch(body)) score -= 50;

    // Future-tense credit promise / bill-due notice → -50
    // Exception: refund from official sender partially offset by +15 sender bonus
    if (_futureCreditRe.hasMatch(body)) score -= 50;

    // Billing statement / payment-due notice → -60 (definitively not a transaction)
    if (_billStatementRe.hasMatch(body)) score -= 60;

    // URL / link in SMS → -40 (real bank txn SMS very rarely have links)
    if (_urlRe.hasMatch(body)) score -= 40;

    // Reward points language → -35
    if (_rewardPointsRe.hasMatch(body)) score -= 35;

    // Broadcast marketing language → -25
    if (_broadcastRe.hasMatch(body)) score -= 25;

    // ── CONTEXTUAL AMOUNT POSITION CHECK ──────────────────────────────────
    // Check whether the FIRST amount in the SMS appears immediately after
    // a conditional/promo phrase. If so, subtract more points.
    if (_isPromoPositionedAmount(body)) score -= 30;

    return score;
  }

  /// Returns true when the first Rs/INR/₹ amount in the SMS appears within
  /// 60 characters AFTER a conditional phrase like "on spend of", "get",
  /// "earn", "worth", "of up to" — i.e. it's an offer threshold, not a txn amount.
  bool _isPromoPositionedAmount(String body) {
    final amountMatch = _hasAmountRe.firstMatch(body);
    if (amountMatch == null) return false;

    // Look at the 80 characters BEFORE the amount for promo intro words
    final start = amountMatch.start;
    final prefix = body.substring(0, start).toLowerCase();
    final prefixWindow = prefix.length > 80 ? prefix.substring(prefix.length - 80) : prefix;

    return RegExp(
      r'(?:get|earn|win|avail|save|enjoy|flat|upto|up to|extra|bonus|'
      r'of up to|worth|cashback of|discount of|voucher of|reward of|'
      r'offer of|benefit of|on spend(?:ing|s)? of|on order(?:s)? of|'
      r'on purchase(?:s)? of|on recharge of|on transaction(?:s)? of|'
      r'max(?:imum)?|min(?:imum)?|up to)\s*$',
      caseSensitive: false,
    ).hasMatch(prefixWindow.trimRight());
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
    // 0. Transit / Metro shortcut (high confidence)
    if (body.contains('Mumbai Metro') || body.contains('Metro-3') || body.contains('NCMC')) {
      return 'Mumbai Metro Card';
    }

    // 1. Try BOB "Cr. to VPA" pattern (e.g. Cr. to blinkit1.paytm@hdfcbank, Cr. to airbnbpaymentsi...)
    final crToMatch = _merchantCrToVpaRe.firstMatch(body);
    if (crToMatch != null) {
      final vpa = crToMatch.group(1)?.trim();
      if (vpa != null && vpa.isNotEmpty) return _cleanVpaMerchant(vpa);
    }

    // 2. Try "by MERCHANT" pattern (e.g. by SECURITIES AND)
    final byMatch = _merchantThruByRe.firstMatch(body);
    if (byMatch != null) {
      final m = _sanitizeMerchant(byMatch.group(1)?.trim());
      if (m != null) return m;
    }

    // 3. Try ATM Withdrawal pattern
    final atmMatch = _merchantAtmRe.firstMatch(body);
    if (atmMatch != null) {
      final loc = atmMatch.group(1)?.trim();
      if (loc != null && loc.isNotEmpty) return 'ATM Cash (${_cleanMerchant(loc)})';
      return 'ATM Withdrawal';
    }

    // 4. Try "at MERCHANT"
    final atMatch = _merchantAtRe.firstMatch(body);
    if (atMatch != null) {
      final m = _sanitizeMerchant(atMatch.group(1)?.trim());
      if (m != null) return m;
    }

    // 5. Try VPA (UPI ID)
    final vpaMatch = _merchantVpaRe.firstMatch(body);
    if (vpaMatch != null) {
      final m = vpaMatch.group(1)?.trim();
      if (m != null && m.length > 1) return _cleanVpaMerchant(m);
    }

    // 6. Try "to PERSON/STORE" or "paid to PERSON"
    final toMatch = _merchantToRe.firstMatch(body);
    if (toMatch != null) {
      final m = _sanitizeMerchant(toMatch.group(1)?.trim());
      if (m != null) return m;
    }

    // 7. Try "from PERSON/COMPANY"
    final fromMatch = _merchantFromRe.firstMatch(body);
    if (fromMatch != null) {
      final m = _sanitizeMerchant(fromMatch.group(1)?.trim());
      if (m != null) return m;
    }

    return null;
  }

  /// Returns null if the string is a pure number, a currency word, or a bank jargon word
  /// that should NOT be used as a merchant name.
  String? _sanitizeMerchant(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final trimmed = raw.trim();
    // Reject pure-digit merchants (e.g. "500", "67", "4500.00")
    if (RegExp(r'^[\d,\.]+$').hasMatch(trimmed)) return null;
    // Reject single character
    if (trimmed.length < 2) return null;
    // Reject currency / jargon words
    if (_invalidMerchantRe.hasMatch(trimmed)) return null;
    final cleaned = _cleanMerchant(trimmed);
    if (cleaned.isEmpty) return null;
    // Final check: cleaned result is still a digit-only string
    if (RegExp(r'^[\d,\.]+$').hasMatch(cleaned)) return null;
    return cleaned;
  }

  String? extractAccount(String body) {
    final match = _accountRe.firstMatch(body);
    if (match != null) {
      // Group 1 = standard pattern (A/C XXXXXX1234), Group 2 = alternate (••1234)
      return match.group(1) ?? match.group(2);
    }
    // Fallback: ••XXXX or ****XXXX patterns
    final fb = _accountFallbackRe.firstMatch(body);
    return fb?.group(1);
  }

  // Time pattern inside SMS body: HH:MM:SS or HH:MM (24h)
  static final _timeRe = RegExp(r'\b(\d{1,2}):(\d{2})(?::(\d{2}))?\b');

  DateTime? extractDate(String body) {
    int? hour, minute, second;
    final timeMatch = _timeRe.firstMatch(body);
    if (timeMatch != null) {
      hour = int.tryParse(timeMatch.group(1)!);
      minute = int.tryParse(timeMatch.group(2)!);
      second = int.tryParse(timeMatch.group(3) ?? '0');
      // Sanity-check: valid hour and minute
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
    // Quick commerce
    if (lower.contains('blinkit')) return 'Blinkit';
    if (lower.contains('swiggy')) return 'Swiggy';
    if (lower.contains('zomato')) return 'Zomato';
    if (lower.contains('zepto')) return 'Zepto';
    if (lower.contains('bigbasket') || lower.contains('innovativeretail')) return 'BigBasket';
    if (lower.contains('dunzo')) return 'Dunzo';
    if (lower.contains('instamart')) return 'Swiggy Instamart';
    // Stays / Travel
    if (lower.contains('airbnb')) return 'Airbnb Homestays';
    if (lower.contains('oyo') || lower.contains('oyorooms')) return 'OYO Rooms';
    if (lower.contains('makemytrip') || lower.contains('mmt')) return 'MakeMyTrip';
    if (lower.contains('goibibo')) return 'Goibibo';
    if (lower.contains('irctc')) return 'IRCTC Railways';
    // Cabs
    if (lower.contains('uber')) return 'Uber India';
    if (lower.contains('ola') && !lower.contains('bolaare')) return 'Ola Cabs';
    if (lower.contains('rapido')) return 'Rapido';
    // E-commerce
    if (lower.contains('amazon') || lower.contains('amzn')) return 'Amazon';
    if (lower.contains('flipkart') || lower.contains('fkrt')) return 'Flipkart';
    if (lower.contains('meesho')) return 'Meesho';
    if (lower.contains('myntra')) return 'Myntra';
    if (lower.contains('ajio')) return 'Ajio';
    if (lower.contains('nykaa')) return 'Nykaa';
    if (lower.contains('tatacliq')) return 'Tata CLiQ';
    // Food
    if (lower.contains('dominos') || lower.contains('domino')) return 'Domino\'s Pizza';
    if (lower.contains('mcdonalds') || lower.contains('mcdonald')) return 'McDonald\'s';
    if (lower.contains('kfc')) return 'KFC';
    if (lower.contains('pizzahut')) return 'Pizza Hut';
    if (lower.contains('starbucks')) return 'Starbucks';
    // Payments
    if (lower.contains('paytmqr') || lower.contains('paytm')) return 'Paytm Merchant';
    if (lower.contains('gpay') || lower.contains('tez')) return 'GPay Merchant';
    if (lower.contains('phonepe')) return 'PhonePe Merchant';
    if (lower.contains('pinelabs')) return 'Pine Labs';
    if (lower.contains('cred')) return 'CRED';
    // Invest / Finance
    if (lower.contains('groww') || lower.contains('gr0ww')) return 'Groww Invest';
    if (lower.contains('zerodha') || lower.contains('kite')) return 'Zerodha';
    if (lower.contains('upstox')) return 'Upstox';
    if (lower.contains('smallcase')) return 'Smallcase';
    if (lower.contains('coin')) return 'Zerodha Coin';
    // Utilities & Bills
    if (lower.contains('bescom') || lower.contains('msedcl') || lower.contains('tpddl')) return 'Electricity Bill';
    if (lower.contains('bsnl')) return 'BSNL';
    if (lower.contains('jio')) return 'Jio Recharge';
    if (lower.contains('airtel')) return 'Airtel Recharge';
    if (lower.contains('vi') && lower.contains('tele')) return 'Vi Recharge';
    // Transit
    if (lower.contains('ncmc') || lower.contains('metro')) return 'Mumbai Metro NCMC';
    // Generic SBIPMO pattern (SBI payment order - often internal/NEFT)
    if (lower.contains('sbipmo') || lower.contains('sbiepay')) return 'SBI Transfer';

    // Extract readable handle before @
    final parts = vpa.split('@');
    if (parts.isNotEmpty) {
      // Remove trailing digits (e.g. paytmqr281005050101150qre30z8gr -> remove after known prefix)
      final handle = parts[0]
          .replaceAll(RegExp(r'\d+$'), '')
          .replaceAll(RegExp(r'^(paytmqr|rzp|gpay|phone|upi)', caseSensitive: false), '')
          .trim();
      if (handle.length > 1) return _cleanMerchant(handle);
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
