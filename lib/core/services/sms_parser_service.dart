// lib/core/services/sms_parser_service.dart

import 'dart:convert';
import 'package:crypto/crypto.dart';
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

class SmsParserService {
  static const int currentParserVersion = 3;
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
    r'free\s+cash\s+(?:is\s+)?credited|freebies\s*\(|worth\s+rs\.?\s*\d+\+?\)\s+has\s+been\s+credited|'
    r'offer\s+can\s+unlock|unlock\s+up\s+to|pre-approved\s+limit|check\s+free\s+and\s+visit|'
    r'loan\s+is\s+ready\s+to\s+be\s+credited|check\s+your\s+eligibility|apply\s+for\s+loan|'
    r'simple\s+working\s+in\s+spare\s+time|recruitment\s+salary|'
    r'withdraw\s+now\s*:?\s*(?:https?:\/\/)?bit\.ly|'
    r'successfully\s+created\s+a\s+mandate|successfully\s+revoked\s+a\s+mandate|'
    r'mandate\s+on\s+[a-zA-Z0-9\s]+for\s+a\s+frequency|frequency\s+of\s+aspresented|'
    r'upi\s+autopay\s+(?:mandate\s+)?(?:created|registered|approved|modified)|'
    r'mandate\s+(?:created|registered|approved)|'
    r'automatic\s+payment\s+of\s+.*?\s+has\s+been\s+setup|autopay\s+.*?\s+has\s+been\s+setup|'
    r'upi-?mandate\s+collect\s+request|login\s+into\s+.*?\s+to\s+authorize|'
    r'verification\s+code|authentication\s+code|one\s+time\s+password|login\s+otp|'
    r'is\s+(?:your\s+|the\s+)?otp|otp\s+for|do\s+not\s+(?:share|disclose)\s+(?:this\s+|your\s+)?otp|use\s+otp|'
    r'failed\s+login\s+attempt|security\s+alert|consent\s+to\s+issue|'
    r'kyc\s+(?:pending|expired|update)|re-?kyc|update\s+your\s+(?:pan|kyc|nominee)|register\s+nominee|'
    r'cibil\s+score|credit\s+score|'
    r'portfolio\s+update|current\s+value\s*:\s*(?:rs\.?|inr|₹)|total\s+returns\s*:\s*(?:rs\.?|inr|₹)|'
    r'your\s+passbook\s+balance|is\s+being\s+sent\s+to\s+your\s+aadhaar-linked\s+bank\s+account|'
    r'we\s+have\s+received\s+rs\.?\s*[\d,]+(?:\.\d{1,2})?\s+in\s+your\s+account.*?angel\s+one|'
    r'refund\s+(?:of\s+.*?)?(?:has\s+been\s+|is\s+)?(?:initiated|processed)|'
    r'refund\s+for\s+order\s+.*?\s+(?:has\s+been\s+)?processed|'
    r'if\s+not\s+credited\s+in\s+\d+\s+days|'
    r'initiated\s+(?:a\s+)?refund\s+of|should\s+reflect\s+in\s+\d+|'
    r'your\s+refund\s+reference\s+number|refund\s+will\s+be\s+initiated|refund\s+of\s+[\d\.]+\s+neucoin|'
    r'will\s+(?:be\s+credited|reflect)\s+in\s+\d+|'
    r'recharge\s+(?:now\s+)?(?:with|jio|airtel|vi)|plan\s+(?:expires?\s+soon|is\s+expiring)|'
    r'unlimited\s+5g|has\s+requested\s+(?:a\s+)?(?:money|payment)|requested\s+payment\s+of|'
    r'you\s+can\s+pay\s+through\s+this\s+link|on\s+approving\s+the\s+request|requested\s+money\s+from\s+you|'
    r'reported\s+your\s+fund\s+bal|securities\s+bal\s+0|broker-bse|broker-nse)\b|'
    r'api\.whatsapp\.com|wa\.me\/|रिचार्ज\s+करें|प्लान\s+जल्द\s+ही\s+समाप्त|अनलिमिटेड\s+5G)',
    caseSensitive: false,
  );

  static final _phoneSenderRe = RegExp(r'^(?:\+?91)?[6-9]\d{9}$');
  static final _promoDltSenderRe = RegExp(r'^[A-Za-z0-9]{2}-[A-Za-z0-9]+-P$', caseSensitive: false);
  static final _urlRe = RegExp(
    r'(?:https?:\/\/|www\.|\b[a-z0-9\-]{2,}\.(?:ly|me|io|co|pe|cc|im|in|link)\/\S+)',
    caseSensitive: false,
  );

  // Official Indian Telecom Bank / Fintech DLT Sender Headers
  static final _financialSenderRe = RegExp(
    r'^(?:[A-Za-z]{2}-)?'
    r'(?:BOBSMS|BOBTXN|BOB|HDFCBK|SBIINB|SBIBNK|SBIUPI|ICICIB|ICICIT|AXISBK|KOTAKB|YESBK|IDFCBK|IDFCFB|AUBK|'
    r'INDUSB|PNBSMS|BOIIND|CANBNK|UNIONB|IOBSMS|CENTBK|SYNDBK|PAYTMB|AIRTEL|JIOPAY|'
    r'GPAY|PAYTM|PHONEPE|BHIMUPI|NSDLPB|FREECRG|AMZNPAY|ATMSBI|FEDERAL|RBLBNK|'
    r'SBICRD|HDFCCRD|ICICRD|AXISCRD|KOTKBK|INDBNK|BANDHAN|UCOBNK|MAHABK|'
    r'CSFB|BARODAB|CORPBK|DENABNK|VIJBNK|ALBANK|OABANK|CRED|ONECRD|'
    r'SLICEC|UNICRD|MOBIKW|SLICEP|FIACNT|JUPITR|NSPAY|SWIGGY|ZOMATO|IRSMSa|IRSMSA|'
    r'PAYUIB|EASEBZ|RZRPAY|RAZOR|'
    r'IPPB|UJJIVN|ESAF|JSFB|NAVIPY|EPFOHO)',
    caseSensitive: false,
  );

  // ─────────────────────────────────────────────────────────────────────────
  // 2. GRAMMAR-BASED POSITIONAL TOKENS & PREPOSITIONS
  // ─────────────────────────────────────────────────────────────────────────

  static final _amountRe = RegExp(
    r'(?:Rs\.?|INR|₹|USD|EUR|GBP|loaded with|debited by|debited for|credited by|credited with|spent|paid|payment of)\s*([A-Za-z]{0,3}\s*[\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _strictAmountRe = RegExp(
    r'(?:Rs\.?|INR|₹|USD|EUR|GBP)\s*([\d,]+(?:\.\d{1,2})?)'
    r'|(?:loaded with|debited by|debited for|credited by|credited with)\s*(?:Rs\.?|INR|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final _hasAmountRe = RegExp(
    r'(?:Rs\.?|INR|₹|USD|loaded with|debited by|debited for|credited by|credited with)\s*[\d,]+'
    r'|(?:spent|paid|withdrawn|transferred)\s+(?:Rs\.?|INR|₹)?\s*[\d,]+',
    caseSensitive: false,
  );

  static final _completedDebitRe = RegExp(
    r'\b(?:has been debited|is debited|was debited|debited from|debited to|debited for|'
    r'transferred from|amount deducted is|has succeeded|successfully processed|'
    r'spent on|spent at|spent using|paid at|paid to|payment (?:of|done|made|successful)|'
    r'purchase of|purchase at|charged to|auto-debited|auto debit|emi deducted|'
    r'withdrawn from|cash withdrawal|cash removed|emi of|emi debited|'
    r'autopay deducted|standing instruction|si deducted|Dr\. from|Dr from|Dr\.|used for a transaction)\b|'
    r'\bsent\s+(?:rs\.?|inr|₹)\s*[\d,]+',
    caseSensitive: false,
  );

  static final _completedCreditRe = RegExp(
    r'\b(?:has been credited|is credited|was credited|credited to your|credited to a\/c|'
    r'credited to acct|credited with|received from|received in your|transferred to your|'
    r'refund credited|refund of|salary credited|salary of|neft credited|imps credited|'
    r'upi credited|money received|amount received|Cr\. to|Cr to|Cr\.)\b',
    caseSensitive: false,
  );

  static final _debitVerbRe = RegExp(
    r'\b(?:debited|debit|spent|paid|withdrawn|purchase|deducted|charged|payment of|sent|transferred from|transferred out|cash withdrawal|used at|paid to|sent to|succeeded|Dr\.|Dr|loaded with|autopay|debited for|debited by)\b',
    caseSensitive: false,
  );

  static final _creditVerbRe = RegExp(
    r'\b(?:credited|credit(?:ed)?\s+(?:to|with|from|in)|received|refund|deposited|added\s+to|reward(?:s)?\s+(?:credited|received)|reversal|transferred\s+to\s+your|salary\s+(?:credited|deposited)|stipend|dividend|Credited to|credited with|Cr\.|Cr)\b',
    caseSensitive: false,
  );

  static final _accountRe = RegExp(
    r'(?:(?:A\/C|A\/c|Ac|acct|account|card|credit\s+card|debit\s+card)(?:\s+no\.?|\s+num|\s+number)?(?:\s+(?:ending|ending\s+in|ending\s+with|no\.?|is))?[:\s]*(?:[Xx•\*\.\-]{0,12}|\.{2,6}))(\d{3,4})\b'
    r'|(?:(?:••+|\*{2,4}|XX+|\.{3,}))\s*(\d{3,4})\b'
    r'|(?:(?:ending|ending\s+in|ending\s+with)\s+(?:card\s+|a\/c\s+)?(?:[Xx•\*\.\-]{0,10}))(\d{3,4})\b'
    r'|(?:A\/c\s+)(\d{3,4})\b',
    caseSensitive: false,
  );

  static final _accountFallbackRe = RegExp(
    r'[Xx•\*]{2,}\s*(\d{3,4})(?!\d)',
  );

  static final _refIdExtractorRe = RegExp(
    r'(?:Ref(?:\s*No\.?|erence)?[:\s\.]*|UPI\s*Ref(?:\s*No\.?)?[:\s\.]*|UTR\s*[:\s]*|Txn(?:\s*ID|\s*No\.?|#)?[:\s]*|Auth(?:\s*Code)?[:\s]*|RRN\s*[:\s]*|to:UPI\/|thru\s+UPI\/|UPI\/)\s*([0-9A-Za-z]{4,25})',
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
    r'(?:AvlBal|Avlbl Amt|Avlbal Amt|Available balance|Total Bal|Avl Bal|Available Balance|Bal|Available Balance Rs\.?|Net Bal|Closing Bal|Avl\.?Bal|Avl bal|Avail Bal|Avail Bal Rs|lien amount)[:\s]*(?:is\s*)?(?:Rs\.?|INR|₹)?\s*([\d,]+(?:\.\d{1,2})?)',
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
    r'limit\s+(?:enhancement|increase|upgrade)|credit\s+limit\s+(?:up\s+to|of)|'
    r'convert\s+(?:your\s+)?(?:purchases?|spends?|bill)\s+(?:in)?to\s+emi|'
    r'emi\s+starts?\s+at|no\s+cost\s+emi|avail\s+emi|'
    r'loan\s+(?:offer|approved|eligible)|instant\s+loan|personal\s+loan|apply\s+(?:now|today)\s+for|'
    r'reward\s+points|cashback\s+awaits|claim\s+now|'
    r'upgrade\s+(?:now|your|to)|'
    r'rummy|poker|fantasy|dream11|ludo|cricket\s+league|'
    r'click\s+(?:here|now|to)|tap\s+(?:here|to)|'
    r'download\s+(?:now|app|the)|install\s+(?:app|now)|'
    r'subscribe\s+(?:now|to)|renewal\s+(?:offer|discount))\b',
    caseSensitive: false,
  );

  static final _futureDebitNoticeRe = RegExp(
    r'\b(?:will\s+be\s+(?:auto-?)?(?:debited|deducted|charged)|'
    r'to\s+be\s+(?:auto-?)?(?:debited|deducted)|'
    r'upcoming\s+(?:auto-?debit|emi|sip|mandate|payment)|'
    r'scheduled\s+(?:for|on)\s+\d)\b',
    caseSensitive: false,
  );

  static final _futureCreditRe = RegExp(
    r'\b(?:will\s+be\s+(?:auto-?)?(?:credited|debited|added|transferred|refunded|reversed|due|deducted)|'
    r'shall\s+be\s+(?:credited|debited|added)|'
    r'to\s+be\s+(?:credited|debited)|'
    r'scheduled\s+(?:for|on)|upcoming\s+(?:auto-?debit|emi|sip|mandate|payment)|'
    r'(?:payment|amount|total)\s+(?:due|outstanding|payable)\s+(?:is|of|on)|'
    r'minimum\s+(?:amount\s+)?due|total\s+outstanding|'
    r'(?:get|earn|receive|avail)\s+(?:rs\.?|inr|₹)?\s*[\d,]+(?:\.\d{1,2})?\s*(?:cashback|reward|bonus|back))\b',
    caseSensitive: false,
  );

  static final _billStatementRe = RegExp(
    r'\b(?:(?:pay|clear)\s+(?:now|before|by|today)\s+to\s+avoid|'
    r'to\s+avoid\s+(?:late\s+fee|interest|penalty|charges)|'
    r'interest\s+(?:charges?|will\s+be|may\s+be)|'
    r'total\s+amount\s+due|total\s+amt\s+due|min(?:imum)?\s+amt\s+due|outstanding\s+(?:amount|balance|dues?)|'
    r'bill\s+(?:statement|summary|generated|for\s+the\s+period)|'
    r'e-?statement\s+(?:is\s+ready|generated|for|of)|statement\s+(?:is\s+ready|generated|for|of)|'
    r'due\s+(?:amount|date|on|by)\s+(?:is|:)?\s*(?:Rs\.?|INR|₹)?\s*[\d,]+|'
    r'your\s+(?:credit\s+card\s+)?(?:bill|statement|dues?)\s+(?:of|for|is))\b',
    caseSensitive: false,
  );

  static final _invalidMerchantRe = RegExp(
    r'^(?:[\d,\.]+|Rs\.?|INR|₹|USD|UPI|VPA|POS|ECOM|DEBIT|CREDIT|ATM|CARD|NULL|NA|N\/A|NIL|IMPS|NEFT|RTGS|REF|TXN|DR|CR|ACH|SI|YOU|CUSTOMER|USER|CALL|BANK|BOB|SBI|HDFC|ICICI|AXIS|BOBSMS|SBIBNK|YOUR|ACCOUNT|ENDING|LINKED|VIA|USING|TRANSFER|TRANSFERRED|SUCCESSFUL|PAYMENT|INFO)$',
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
    final trimmedBody = body.trim();
    if (trimmedBody.isEmpty) {
      return ParsedSmsResult(
        hash: _buildHash('', sender: sender, date: smsDate),
        isFinancial: false,
      );
    }

    final intent = _evaluateIntentConfidence(body, sender: sender);
    if (!intent.isFinancial) {
      final hash = _buildHash(body, sender: sender, date: smsDate);
      return ParsedSmsResult(hash: hash, isFinancial: false);
    }

    final amount = extractAmount(body);
    if (amount == null || !amount.isFinite || amount <= 0) {
      final hash = _buildHash(body, sender: sender, date: smsDate);
      return ParsedSmsResult(hash: hash, isFinancial: false);
    }

    final type = extractType(body);
    final account = extractAccount(body);
    final extractedDate = extractDate(body, smsDate: smsDate);
    final date = extractedDate ?? smsDate ?? DateTime.now();
    final hasExplicitTime = _timeRe.hasMatch(body) || extractedDate == null;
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
      hasExplicitTime: hasExplicitTime,
      amount: amount,
      type: type,
      account: account,
      refId: refId,
    );

    final needsReview = intent.isBorderline ||
        merchant == null ||
        merchant.trim().isEmpty ||
        merchant.toLowerCase() == 'other expense' ||
        merchant.toLowerCase() == 'bank transfer / upi' ||
        merchant.toLowerCase() == 'inward transfer';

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

  double? extractAvailableBalance(String body) {
    final match = _avlBalRe.firstMatch(body);
    final rawGroup = match?.group(1);
    if (rawGroup == null) return null;
    final val = double.tryParse(rawGroup.replaceAll(',', ''));
    return (val != null && val.isFinite && val >= 0) ? val : null;
  }

  String? extractReferenceId(String body) {
    final match = _refIdExtractorRe.firstMatch(body);
    return match?.group(1);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 4. HEURISTIC INTENT FILTER & ANTI-SPAM DEFENSE
  // ─────────────────────────────────────────────────────────────────────────

  bool isFinancialSms(String body, {String? sender}) {
    return _evaluateIntentConfidence(body, sender: sender).isFinancial;
  }

  ({bool isFinancial, bool isBorderline}) _evaluateIntentConfidence(
    String body, {
    String? sender,
  }) {
    final trimmedSender = sender?.trim();
    if (trimmedSender != null && _phoneSenderRe.hasMatch(trimmedSender)) {
      return (isFinancial: false, isBorderline: false);
    }
    if (_declinedRe.hasMatch(body)) return (isFinancial: false, isBorderline: false);
    if (_promoCreditOrMandateRe.hasMatch(body)) return (isFinancial: false, isBorderline: false);
    if (_billStatementRe.hasMatch(body)) return (isFinancial: false, isBorderline: false);
    if (_futureDebitNoticeRe.hasMatch(body)) return (isFinancial: false, isBorderline: false);
    if (_conditionalAmountRe.hasMatch(body)) return (isFinancial: false, isBorderline: false);

    final hasCompletedDebit = _completedDebitRe.hasMatch(body);
    final hasCompletedCredit = _completedCreditRe.hasMatch(body);
    final hasAccount = _accountRe.hasMatch(body) || _accountFallbackRe.hasMatch(body);
    final hasRef = _refIdExtractorRe.hasMatch(body) || _txnRefScoreRe.hasMatch(body);
    final hasAvlBal = _avlBalRe.hasMatch(body);
    final hasAccountOrRef = hasAccount || hasRef || hasAvlBal;
    final hasStrongBankProof = (hasCompletedDebit || hasCompletedCredit) && hasAccountOrRef;

    // TRAI DLT Promotional (-P) headers: only allow if there is unmistakable ledger proof
    // and no promotional trigger or link.
    final isPromoDltSender = trimmedSender != null && _promoDltSenderRe.hasMatch(trimmedSender);
    if (isPromoDltSender && (!(hasStrongBankProof && hasAccount) || _promoTriggerRe.hasMatch(body))) {
      return (isFinancial: false, isBorderline: false);
    }

    // If future credit phrasing exists and there is NO completed action, reject it
    if (_futureCreditRe.hasMatch(body) && !hasCompletedDebit && !hasCompletedCredit) {
      return (isFinancial: false, isBorderline: false);
    }

    // If promo triggers exist but we have solid proof of a completed transaction on an account, keep it
    if (_promoTriggerRe.hasMatch(body) && !hasStrongBankProof) {
      return (isFinancial: false, isBorderline: false);
    }

    final hasUrl = _urlRe.hasMatch(body);
    if (hasUrl && !hasStrongBankProof) {
      return (isFinancial: false, isBorderline: false);
    }

    final isOfficialSender = trimmedSender != null && _financialSenderRe.hasMatch(trimmedSender);

    if (!_hasAmountRe.hasMatch(body)) return (isFinancial: false, isBorderline: false);

    final hasActionVerb = hasCompletedDebit ||
        hasCompletedCredit ||
        _debitVerbRe.hasMatch(body) ||
        _creditVerbRe.hasMatch(body);
    if (!hasActionVerb) return (isFinancial: false, isBorderline: false);

    final structuralScore = _contextScore(body, isOfficialSender: isOfficialSender);
    final nlpScore = _microNlpScore(
      body,
      isOfficialSender: isOfficialSender,
      hasUrl: hasUrl,
      hasAccountOrRef: hasAccountOrRef,
    );
    final totalScore = structuralScore + nlpScore;
    final threshold = isOfficialSender ? 30 : 48;

    if (totalScore < threshold) {
      return (isFinancial: false, isBorderline: false);
    }

    // Flag borderline / unseen templates for quick user confirmation in the review strip
    final isBorderline = !isOfficialSender && !hasAccountOrRef && totalScore < 85;
    return (isFinancial: true, isBorderline: isBorderline);
  }

  static const Map<String, int> _positiveLexicon = {
    'debited': 24,
    'credited': 24,
    'spent': 20,
    'withdrawn': 22,
    'deducted': 18,
    'paid': 12,
    'received': 12,
    'loaded': 14,
    'avlbal': 28,
    'avlbl': 24,
    'vpa': 22,
    'utr': 24,
    'rrn': 24,
    'imps': 22,
    'neft': 22,
    'rtgs': 22,
    'upi': 14,
    'acct': 20,
    'atm': 14,
    'pos': 12,
    'ecom': 12,
    'mandate': -16,
  };

  static const Map<String, int> _negativeLexicon = {
    'otp': -45,
    'verification': -35,
    'code': -18,
    'login': -24,
    'password': -36,
    'win': -28,
    'winner': -35,
    'prize': -38,
    'lottery': -45,
    'congratulations': -26,
    'lucky': -28,
    'free': -20,
    'freebies': -35,
    'cashback': -18,
    'discount': -28,
    'offer': -22,
    'off': -14,
    'sale': -24,
    'deal': -22,
    'voucher': -28,
    'coupon': -28,
    'promo': -24,
    'bonus': -20,
    'loan': -30,
    'eligible': -30,
    'eligibility': -32,
    'apply': -24,
    'unlock': -28,
    'claim': -30,
    'withdraw': -26,
    'kyc': -34,
    'cibil': -40,
    'expires': -24,
    'expiring': -24,
    'hurry': -35,
    'today': -6,
    'recharge': -26,
    'unlimited': -26,
    'validity': -24,
    'click': -24,
    'tap': -20,
    'download': -24,
    'install': -28,
    'whatsapp': -32,
    'telegram': -35,
    'shop': -20,
    'salary': -8,
    'recruitment': -40,
    'spare': -16,
  };

  static final _tokenSplitRe = RegExp(r'[^a-z0-9/]+');
  static final _positiveBigramRe = RegExp(
    r'\b(?:available balance|total bal|avl bal|net bal|closing bal|not you\?|block card|a/c|dr\.|cr\.)\b',
    caseSensitive: false,
  );
  static final _negativeBigramRe = RegExp(
    r'\b(?:spare time|part time|work from home|pre-approved|order now|check now|apply now|shop now|claim now|click here|tap here)\b',
    caseSensitive: false,
  );

  int _microNlpScore(
    String body, {
    required bool isOfficialSender,
    required bool hasUrl,
    required bool hasAccountOrRef,
  }) {
    final lower = body.toLowerCase();
    final seen = <String>{};
    int score = 0;

    for (final rawToken in lower.split(_tokenSplitRe)) {
      if (rawToken.length < 2 || !seen.add(rawToken)) continue;
      final pos = _positiveLexicon[rawToken];
      if (pos != null) score += pos;
      final neg = _negativeLexicon[rawToken];
      if (neg != null) score += neg;
    }

    score += _positiveBigramRe.allMatches(lower).length * 16;
    score -= _negativeBigramRe.allMatches(lower).length * 28;

    if (hasUrl && !isOfficialSender && !hasAccountOrRef) {
      score -= 45;
    } else if (hasUrl && !hasAccountOrRef) {
      score -= 20;
    }

    return score.clamp(-120, 120);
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
    // 1. Try strict amount regex first
    final strictMatch = _strictAmountRe.firstMatch(body);
    if (strictMatch != null) {
      final raw = (strictMatch.group(1) ?? strictMatch.group(2))?.replaceAll(',', '');
      final val = raw != null ? double.tryParse(raw) : null;
      if (val != null && val.isFinite && val > 0) return val;
    }

    // 2. Fallback to general amount regex
    final match = _amountRe.firstMatch(body);
    final rawGroup = match?.group(1);
    if (rawGroup == null) return null;
    final raw = rawGroup.replaceAll(',', '').replaceAll(RegExp(r'^[A-Za-z\s]+'), '');
    final val = double.tryParse(raw);
    return (val != null && val.isFinite && val > 0) ? val : null;
  }

  String extractType(String body) {
    final hasUserDebit = _debitVerbRe.hasMatch(body) || _completedDebitRe.hasMatch(body);
    final hasUserCredit = _creditVerbRe.hasMatch(body) || _completedCreditRe.hasMatch(body);

    if (hasUserDebit && hasUserCredit) {
      // Classic Indian SMS pattern: "A/C XX1234 debited ... and credited to VPA xyz" -> user was debited
      if (RegExp(r'\b(?:debited|spent|paid|withdrawn|dr\.|loaded)\b.*?\b(?:credited\s+to|cr\.\s+to|transfer\s+to)\b', caseSensitive: false).hasMatch(body)) {
        return 'debit';
      }
      // "credited ... from" -> user was credited
      if (RegExp(r'\b(?:credited|received|cr\.)\b.*?\b(?:from|by)\b', caseSensitive: false).hasMatch(body)) {
        return 'credit';
      }
      final debitPos = RegExp(r'\b(?:debited|spent|paid|withdrawn|dr\.)\b', caseSensitive: false).firstMatch(body)?.start ?? 999999;
      final creditPos = RegExp(r'\b(?:credited|received|cr\.)\b', caseSensitive: false).firstMatch(body)?.start ?? 999999;
      return debitPos <= creditPos ? 'debit' : 'credit';
    }

    if (hasUserDebit) return 'debit';
    if (hasUserCredit) return 'credit';
    return 'debit';
  }

  String? extractAccount(String body) {
    final match = _accountRe.firstMatch(body);
    if (match != null) {
      for (int i = 1; i <= match.groupCount; i++) {
        final g = match.group(i);
        if (g != null && g.isNotEmpty && g.length >= 3 && g.length <= 4) {
          return g;
        }
      }
    }
    final fb = _accountFallbackRe.firstMatch(body);
    return fb?.group(1);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // 5. GRAMMAR BOUNDED MERCHANT SLOT EXTRACTOR
  // ─────────────────────────────────────────────────────────────────────────

  String? extractMerchant(String body, {String? sender}) {
    final lowerBody = body.toLowerCase();

    // 1. Specific well-known entity checks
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

    // 2. UPI Info / P2M / P2P structured tags
    // e.g. Info: UPI/P2M/123456789012/SWIGGY or UPI/123456789012/CHAI POINT or through UPI/123456789012/CHAI POINT
    final upiInfoMatch = RegExp(
      r'(?:Info:\s*|through\s+|thru\s+|for\s+)?UPI\/(?:P2M\/|P2P\/)?(?:[0-9A-Za-z]+\/)?([A-Za-z0-9 .&\-_@]+?)(?:\s*(?:\.|\,|\;|\bTotal\b|\bAvlBal\b|\bAvlbl\b|\bAvl\s+Bal\b|\bBal\b|\/|\n|$))',
      caseSensitive: false,
    ).firstMatch(body);

    if (upiInfoMatch != null) {
      final rawTag = upiInfoMatch.group(1)?.trim();
      if (rawTag != null && rawTag.isNotEmpty && !_invalidMerchantRe.hasMatch(rawTag)) {
        final cleaned = rawTag.contains('@') ? _cleanVpaMerchant(rawTag) : _cleanMerchant(rawTag);
        if (cleaned.isNotEmpty && !_invalidMerchantRe.hasMatch(cleaned)) {
          return cleaned;
        }
      }
    }

    // 3. NEFT / IMPS specific extraction
    if (lowerBody.contains('thru neft') || lowerBody.contains('neft utr') || lowerBody.contains('by neft') || lowerBody.contains('by imps')) {
      final byMatch = RegExp(
        r'\bby\s+([A-Za-z0-9 .&\-]{2,40}?)(?:\s*(?:[\.,;\/\n]|\bTotal\b|\bAvlBal\b|\bAvlbl\b|\bAvl\s+Bal\b|\bBal\b|$))',
        caseSensitive: false,
      ).firstMatch(body);
      if (byMatch != null) {
        final raw = byMatch.group(1)?.trim();
        if (raw != null && raw.isNotEmpty && !_invalidMerchantRe.hasMatch(raw)) {
          return _cleanMerchant(raw);
        }
      }
    }

    // 4. Multi-Preposition Targeted Extraction
    final targetedPatterns = [
      // PayU / Gateway: "done for Hardcastle Restaurants Pvt Ltd has succeeded"
      RegExp(r"\bdone\s+for\s+([A-Za-z0-9 .&\-']{2,50}?)\s+(?:has\s+succeeded|successfully)", caseSensitive: false),
      // "at STORE" e.g. "at ZARA MUMBAI", "at RELIANCE RETAIL", "at CHAI POINT"
      RegExp(r"\bat\s+([A-Za-z0-9 .&\-']{2,40}?)(?:\s+(?:on\s+\d|via\s+|using\s+|from\s+|with\s+|Ref|Txn|Avl|Avail|Bal|$)|[\.,;\n]|$)", caseSensitive: false),
      // "to VPA" / "Cr. to <vpa>" / "credited to <vpa>"
      RegExp(r"\b(?:to\s+VPA|towards\s+VPA|Cr\.\s+to|credited\s+to\s+(?:VPA\s+)?)\s*([A-Za-z0-9.\-_]+@[A-Za-z0-9.\-_]+)", caseSensitive: false),
      RegExp(r"\b(?:to\s+VPA|towards\s+VPA|Cr\.\s+to|credited\s+to\s+VPA)\s+([A-Za-z0-9.\-_@]+)", caseSensitive: false),
      // "transfer to" / "transferred to"
      RegExp(r"\b(?:transfer\s+to|transferred\s+to|trf\s+to)\s+([A-Za-z0-9.\-_@]+)", caseSensitive: false),
      // "to <VPA>" before generic store extraction so @handles are not truncated
      RegExp(r"\bto\s+([A-Za-z0-9.\-_]+@[A-Za-z0-9.\-_]+)", caseSensitive: false),
      // "towards STORE"
      RegExp(r"\btowards\s+([A-Za-z0-9 .&\-']{2,40}?)(?:\s+(?:on\s+\d|via\s+|using\s+|from\s+|Ref|Txn|Avl|Avail|Bal|$)|[\.,;\n]|$)", caseSensitive: false),
      // "paid to STORE" / "payment to STORE" / "sent to STORE"
      RegExp(r"\b(?:paid\s+to|payment\s+to|payment\s+of\s+Rs\.?\s*[\d,.]+\s+to|sent\s+to)\s+([A-Za-z0-9 .&\-']{2,40}?)(?:\s+(?:on\s+\d|using\s+|via\s+|from\s+|Ref|Txn|Avl|Avail|Bal|$)|[\.,;\n]|$)", caseSensitive: false),
      // "to STORE" (general)
      RegExp(r"\bto\s+([A-Za-z0-9 .&\-']{2,40}?)(?:\s+(?:on\s+\d|using\s+|via\s+|from\s+|with\s+|Ref|Txn|Avl|Avail|Bal|$)|[\.,;\n]|$)", caseSensitive: false),
      // "from SENDER" (for credits)
      RegExp(r"\bfrom\s+([A-Za-z0-9 .&\-']{2,40}?)(?:\s+(?:on\s+\d|using\s+|via\s+|Ref|Txn|Avl|Avail|Bal|$)|[\.,;\n]|$)", caseSensitive: false),
      // "spent on STORE"
      RegExp(r"\bspent\s+on\s+([A-Za-z0-9 .&\-']{2,40}?)(?:\s+(?:on\s+\d|using\s+|via\s+|Ref|Txn|Avl|Avail|Bal|$)|[\.,;\n]|$)", caseSensitive: false),
    ];

    for (final pattern in targetedPatterns) {
      final match = pattern.firstMatch(body);
      if (match != null) {
        var candidate = match.group(1)?.trim();
        if (candidate != null && candidate.isNotEmpty) {
          candidate = candidate.replaceAll(RegExp(r'[\.\-_@,;:|/]+$'), '').replaceAll(RegExp(r'^[\.\-_@,;:|/]+'), '').trim();
          
          // Skip invalid candidate that is just account or card mention
          final isCardOrAccount = RegExp(r'^(?:your\s+)?(?:sbi|hdfc|icici|axis|kotak|bank)?\s*(?:credit\s+card|debit\s+card|card|a\/c|account)', caseSensitive: false).hasMatch(candidate);
          final isAmount = RegExp(r'^(?:Rs\.?|INR|₹)?\s*[\d,.]+$', caseSensitive: false).hasMatch(candidate);

          if (!isCardOrAccount && !isAmount && candidate.length > 1 && !_invalidMerchantRe.hasMatch(candidate)) {
            if (candidate.contains('@') || candidate.startsWith('paytmqr') || candidate.startsWith('q')) {
              return _cleanVpaMerchant(candidate);
            }
            return _cleanMerchant(candidate);
          }
        }
      }
    }

    // 5. Bank-specific credit context fallbacks
    if (lowerBody.contains('credited with inr') && lowerBody.contains('bob upi user')) {
      return 'UPI Inward Credit';
    }
    if (lowerBody.contains('from:dep-neft') || lowerBody.contains('thru neft') || lowerBody.contains('neft')) {
      return 'NEFT Inward Credit';
    }

    // 6. Sender-based fallback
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
      if (upSender.contains('OLA') && !upSender.contains('POLAR')) return 'Ola Cabs';
      // Only match CRED if sender is explicitly CRED and not credit cards like SBICRD / HDFCCRD
      if (upSender.contains('CRED') && !upSender.contains('CRD')) return 'CRED';
      if (upSender.contains('EASEBZ')) return 'Easebuzz Payment';
      if (upSender.contains('PAYU')) return 'PayU Merchant';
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

    // Fast mappings with whole-word or exact checks
    if (RegExp(r'\bblinkit\b', caseSensitive: false).hasMatch(lower)) return 'Blinkit';
    if (RegExp(r'\bswiggy\b', caseSensitive: false).hasMatch(lower)) return 'Swiggy';
    if (RegExp(r'\bzomato\b', caseSensitive: false).hasMatch(lower)) return 'Zomato';
    if (RegExp(r'\bzepto\b', caseSensitive: false).hasMatch(lower)) return 'Zepto';
    if (RegExp(r'\b(?:bigbasket|innovativeretail)\b', caseSensitive: false).hasMatch(lower)) return 'BigBasket';
    if (RegExp(r'\bairbnb\b', caseSensitive: false).hasMatch(lower)) return 'Airbnb Homestays';
    if (RegExp(r'\buber\b', caseSensitive: false).hasMatch(lower)) return 'Uber';
    if (RegExp(r'\b(?:ola|ola\s+cabs)\b', caseSensitive: false).hasMatch(lower) && !lower.contains('bolaare')) return 'Ola Cabs';
    if (RegExp(r'\brapido\b', caseSensitive: false).hasMatch(lower) || lower.contains('@rapl')) return 'Rapido';
    if (RegExp(r'\b(?:amazon|amzn)\b', caseSensitive: false).hasMatch(lower)) return 'Amazon';
    if (RegExp(r'\bflipkart\b', caseSensitive: false).hasMatch(lower)) return 'Flipkart';
    if (RegExp(r'\bmyntra\b', caseSensitive: false).hasMatch(lower)) return 'Myntra';
    if (RegExp(r'\bajio\b', caseSensitive: false).hasMatch(lower)) return 'AJIO';
    if (RegExp(r'\bcred\b', caseSensitive: false).hasMatch(lower) && !lower.contains('credit') && !lower.contains('card')) return 'CRED';
    if (RegExp(r'\bgroww\b', caseSensitive: false).hasMatch(lower)) return 'Groww Invest';
    if (RegExp(r'\bzerodha\b', caseSensitive: false).hasMatch(lower)) return 'Zerodha';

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
    if (lower.contains('ccbillpay')) return 'Credit Card Bill Pay';
    if (lower.contains('bdpg2.ir') || lower.contains('irctc')) return 'IRCTC';
    if (lower.contains('railsbiupi')) return 'Indian Railway';
    if (lower.contains('amzn')) return 'Amazon';
    if (lower.contains('flipkart')) return 'Flipkart';
    if (lower.contains('myntra')) return 'Myntra';
    if (lower.contains('ajio')) return 'AJIO';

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
    if (lower.contains('@yesbank') && RegExp(r'^mab\d').hasMatch(lower)) {
      return 'YesBank Merchant (QR)';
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

    // Phone number / numeric VPA e.g. 7016914293@ptaxis or 1000210201000379.9152211066@idbi -> UPI (••4293)
    final phoneMatch = RegExp(r'(?:^|\.)(\d{6,16})@').firstMatch(cleanVpa);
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

  static final _timeRe = RegExp(r'\b(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(?:(AM|PM))?\b', caseSensitive: false);
  static final _dateDmyRe = RegExp(r'\b(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{2,4})\b');
  static final _dateMonthRe = RegExp(
    r'\b(\d{1,2})[\s\-]?'
    r'(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)'
    r'[\s\-]?(\d{2,4})\b',
    caseSensitive: false,
  );
  static final _monthFirstRe = RegExp(
    r'\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)'
    r'[\s\-](\d{1,2})[\s\-](\d{2,4})\b',
    caseSensitive: false,
  );

  DateTime? extractDate(String body, {DateTime? smsDate}) {
    int? hour, minute, second;
    final timeMatch = _timeRe.firstMatch(body);
    if (timeMatch != null) {
      hour = int.tryParse(timeMatch.group(1)!);
      minute = int.tryParse(timeMatch.group(2)!);
      second = int.tryParse(timeMatch.group(3) ?? '0');
      final ampm = timeMatch.group(4)?.toUpperCase();
      if (ampm != null && hour != null) {
        if (ampm == 'PM' && hour < 12) hour += 12;
        if (ampm == 'AM' && hour == 12) hour = 0;
      }
      if (hour != null && (hour > 23 || hour < 0)) hour = null;
      if (minute != null && (minute > 59 || minute < 0)) minute = null;
    }

    DateTime buildDate(int year, int month, int day) {
      if (hour == null &&
          smsDate != null &&
          smsDate.year == year &&
          smsDate.month == month &&
          smsDate.day == day) {
        return DateTime(year, month, day, smsDate.hour, smsDate.minute, smsDate.second);
      }
      return DateTime(year, month, day, hour ?? 0, minute ?? 0, second ?? 0);
    }

    final mMatch = _dateMonthRe.firstMatch(body);
    if (mMatch != null) {
      final day = int.tryParse(mMatch.group(1)!);
      final month = _monthFromAbbr(mMatch.group(2)!);
      final yearRaw = int.tryParse(mMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null && day >= 1 && day <= 31 && year >= 2000 && year <= 2100) {
        return buildDate(year, month, day);
      }
    }

    final mfMatch = _monthFirstRe.firstMatch(body);
    if (mfMatch != null) {
      final month = _monthFromAbbr(mfMatch.group(1)!);
      final day = int.tryParse(mfMatch.group(2)!);
      final yearRaw = int.tryParse(mfMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null && day >= 1 && day <= 31 && year >= 2000 && year <= 2100) {
        return buildDate(year, month, day);
      }
    }

    final dMatch = _dateDmyRe.firstMatch(body);
    if (dMatch != null) {
      final day = int.tryParse(dMatch.group(1)!);
      final month = int.tryParse(dMatch.group(2)!);
      final yearRaw = int.tryParse(dMatch.group(3)!) ?? DateTime.now().year;
      final year = yearRaw < 100 ? 2000 + yearRaw : yearRaw;
      if (day != null && month != null && month >= 1 && month <= 12 && day >= 1 && day <= 31 && year >= 2000 && year <= 2100) {
        return buildDate(year, month, day);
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
      final invCat = _findCategoryByName(categories, 'Investments & Finance') ?? _findCategoryByName(categories, 'Investments & SIP');
      if (invCat != null) return invCat.id;
    }

    if (haystack.contains('zomato') || haystack.contains('swiggy') || haystack.contains('mcdonald') || haystack.contains('domino') || haystack.contains('kfc') || haystack.contains('burger') || haystack.contains('pizza') || haystack.contains('chai point') || haystack.contains('tea stall') || haystack.contains('starbucks')) {
      final foodCat = _findCategoryByName(categories, 'Food & Dining');
      if (foodCat != null) return foodCat.id;
    }

    if (haystack.contains('blinkit') || haystack.contains('zepto') || haystack.contains('bigbasket') || haystack.contains('grocery') || haystack.contains('supermarket') || haystack.contains('kirana')) {
      final grocCat = _findCategoryByName(categories, 'Quick Commerce & Groceries') ?? _findCategoryByName(categories, 'Groceries & Daily Essentials');
      if (grocCat != null) return grocCat.id;
    }

    if (haystack.contains('uber') || haystack.contains('ola') || haystack.contains('rapido') || haystack.contains('irctc') || haystack.contains('railway') || haystack.contains('makemytrip') || haystack.contains('goibibo') || haystack.contains('airbnb')) {
      final travelCat = _findCategoryByName(categories, 'Travel, Cabs & Stays');
      if (travelCat != null) return travelCat.id;
    }

    if (haystack.contains('amazon') || haystack.contains('flipkart') || haystack.contains('myntra') || haystack.contains('ajio') || haystack.contains('meesho') || haystack.contains('shopping') || haystack.contains('h&m') || haystack.contains('zara') || haystack.contains('reliance retail')) {
      final shopCat = _findCategoryByName(categories, 'Shopping & E-Commerce');
      if (shopCat != null) return shopCat.id;
    }

    // Match user-created custom categories first, then default category keywords
    final orderedCats = [
      ...categories.where((c) => !c.isDefault),
      ...categories.where((c) => c.isDefault),
    ];
    for (final cat in orderedCats) {
      if (cat.name.toLowerCase() == 'other' || cat.keywords.isEmpty) continue;
      for (final kw in cat.keywords) {
        final cleanKw = kw.trim().toLowerCase();
        if (cleanKw.isNotEmpty && haystack.contains(cleanKw)) {
          return cat.id;
        }
      }
    }

    final otherCat = _findCategoryByName(categories, 'Other') ?? _findCategoryByName(categories, 'Other & Miscellaneous');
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
    bool hasExplicitTime = true,
    double? amount,
    String? type,
    String? account,
    String? refId,
  }) {
    if (refId != null && refId.isNotEmpty && refId.length >= 6) {
      return sha256.convert(utf8.encode('RRN_${refId.trim().toUpperCase()}')).toString();
    }

    if (amount != null && type != null && date != null) {
      final amountPaise = (amount * 100).round();
      final dateKey = hasExplicitTime
          ? '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}_${date.hour.toString().padLeft(2, '0')}${date.minute.toString().padLeft(2, '0')}${date.second.toString().padLeft(2, '0')}'
          : '${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}';
      final acc = account ?? 'NOACC';
      return sha256.convert(utf8.encode('TXN_${amountPaise}_${type}_${acc}_$dateKey')).toString();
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
