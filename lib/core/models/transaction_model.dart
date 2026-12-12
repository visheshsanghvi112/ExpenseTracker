// lib/core/models/transaction_model.dart

class TransactionType {
  static const String debit = 'debit';
  static const String credit = 'credit';
}

class TransactionSource {
  static const String sms = 'sms';
  static const String manual = 'manual';
}

class TransactionModel {
  final int? id;
  final int amountPaise;
  final int? mySharePaise; // null = unsplit; non-null = personal share in paise
  final String type; // 'debit' | 'credit'
  final int? categoryId;
  final String? merchant;
  final String? note;
  final String? accountLast4;
  final String source; // 'sms' | 'manual'
  final String? smsHash; // for dedup
  final DateTime date;
  final String? rawSms;
  final DateTime createdAt;
  final int? availableBalancePaise;
  final bool needsReview;
  final int parserVersion;
  final bool isUserLocked;

  TransactionModel({
    this.id,
    int? amountPaise,
    double? amount,
    this.mySharePaise,
    required this.type,
    this.categoryId,
    this.merchant,
    this.note,
    this.accountLast4,
    required this.source,
    this.smsHash,
    required this.date,
    this.rawSms,
    required this.createdAt,
    int? availableBalancePaise,
    double? availableBalance,
    this.needsReview = false,
    this.parserVersion = 1,
    this.isUserLocked = false,
  })  : amountPaise = amountPaise ?? (amount != null ? (amount * 100).round() : 0),
        availableBalancePaise = availableBalancePaise ??
            (availableBalance != null ? (availableBalance * 100).round() : null);

  double get amount => amountPaise / 100.0;
  int get effectiveAmountPaise => mySharePaise ?? amountPaise;
  double get effectiveAmount => effectiveAmountPaise / 100.0;
  bool get isSplit => mySharePaise != null;
  double? get availableBalance =>
      availableBalancePaise != null ? availableBalancePaise! / 100.0 : null;

  bool get isDebit => type == TransactionType.debit;
  bool get isCredit => type == TransactionType.credit;

  TransactionModel copyWith({
    int? id,
    int? amountPaise,
    double? amount,
    int? mySharePaise,
    bool clearMyShare = false,
    String? type,
    int? categoryId,
    String? merchant,
    String? note,
    String? accountLast4,
    String? source,
    String? smsHash,
    DateTime? date,
    String? rawSms,
    DateTime? createdAt,
    int? availableBalancePaise,
    double? availableBalance,
    bool? needsReview,
    int? parserVersion,
    bool? isUserLocked,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      amountPaise: amountPaise ??
          (amount != null ? (amount * 100).round() : this.amountPaise),
      mySharePaise: clearMyShare ? null : (mySharePaise ?? this.mySharePaise),
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      merchant: merchant ?? this.merchant,
      note: note ?? this.note,
      accountLast4: accountLast4 ?? this.accountLast4,
      source: source ?? this.source,
      smsHash: smsHash ?? this.smsHash,
      date: date ?? this.date,
      rawSms: rawSms ?? this.rawSms,
      createdAt: createdAt ?? this.createdAt,
      availableBalancePaise: availableBalancePaise ??
          (availableBalance != null
              ? (availableBalance * 100).round()
              : this.availableBalancePaise),
      needsReview: needsReview ?? this.needsReview,
      parserVersion: parserVersion ?? this.parserVersion,
      isUserLocked: isUserLocked ?? this.isUserLocked,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount_paise': amountPaise,
      'my_share_paise': mySharePaise,
      'type': type,
      'category_id': categoryId,
      'merchant': merchant,
      'note': note,
      'account_last4': accountLast4,
      'source': source,
      'sms_hash': smsHash,
      'date': date.millisecondsSinceEpoch,
      'raw_sms': rawSms,
      'created_at': createdAt.millisecondsSinceEpoch,
      'available_balance_paise': availableBalancePaise,
      'needs_review': needsReview ? 1 : 0,
      'parser_version': parserVersion,
      'is_user_locked': isUserLocked ? 1 : 0,
    };
  }

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    final paise = map['amount_paise'] != null
        ? (map['amount_paise'] as num).toInt()
        : (((map['amount'] as num?)?.toDouble() ?? 0.0) * 100).round();
    final avlPaise = map['available_balance_paise'] != null
        ? (map['available_balance_paise'] as num).toInt()
        : (map['available_balance'] != null
            ? ((map['available_balance'] as num).toDouble() * 100).round()
            : null);
    return TransactionModel(
      id: map['id'] as int?,
      amountPaise: paise,
      mySharePaise: (map['my_share_paise'] as num?)?.toInt(),
      type: map['type'] as String,
      categoryId: map['category_id'] as int?,
      merchant: map['merchant'] as String?,
      note: map['note'] as String?,
      accountLast4: map['account_last4'] as String?,
      source: map['source'] as String? ?? TransactionSource.manual,
      smsHash: map['sms_hash'] as String?,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      rawSms: map['raw_sms'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      availableBalancePaise: avlPaise,
      needsReview: (map['needs_review'] as int? ?? 0) == 1,
      parserVersion: (map['parser_version'] as num?)?.toInt() ?? 1,
      isUserLocked: (map['is_user_locked'] as int? ?? 0) == 1,
    );
  }
}
