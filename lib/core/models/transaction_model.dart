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
  final double amount;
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
  final bool isReimbursable;
  final bool isOwedByFriend;
  final double? availableBalance;
  final bool needsReview;

  const TransactionModel({
    this.id,
    required this.amount,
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
    this.isReimbursable = false,
    this.isOwedByFriend = false,
    this.availableBalance,
    this.needsReview = false,
  });

  bool get isDebit => type == TransactionType.debit;
  bool get isCredit => type == TransactionType.credit;

  TransactionModel copyWith({
    int? id,
    double? amount,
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
    bool? isReimbursable,
    bool? isOwedByFriend,
    double? availableBalance,
    bool? needsReview,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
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
      isReimbursable: isReimbursable ?? this.isReimbursable,
      isOwedByFriend: isOwedByFriend ?? this.isOwedByFriend,
      availableBalance: availableBalance ?? this.availableBalance,
      needsReview: needsReview ?? this.needsReview,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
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
      'is_reimbursable': isReimbursable ? 1 : 0,
      'is_owed_by_friend': isOwedByFriend ? 1 : 0,
      'available_balance': availableBalance,
      'needs_review': needsReview ? 1 : 0,
    };
  }

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'] as int?,
      amount: (map['amount'] as num).toDouble(),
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
      isReimbursable: (map['is_reimbursable'] as int? ?? 0) == 1,
      isOwedByFriend: (map['is_owed_by_friend'] as int? ?? 0) == 1,
      availableBalance: (map['available_balance'] as num?)?.toDouble(),
      needsReview: (map['needs_review'] as int? ?? 0) == 1,
    );
  }
}
