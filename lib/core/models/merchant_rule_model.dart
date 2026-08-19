// lib/core/models/merchant_rule_model.dart

class MerchantRuleModel {
  final int? id;
  final String pattern; // e.g. "paytmqr5f904k", "7016914293@ptaxis", "blinkit"
  final String merchantName; // e.g. "Raju Chaiwala", "Vishesh Sharma", "Blinkit"
  final int? categoryId; // e.g. Food & Dining category id
  final DateTime createdAt;
  final DateTime updatedAt;

  MerchantRuleModel({
    this.id,
    required this.pattern,
    required this.merchantName,
    this.categoryId,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  MerchantRuleModel copyWith({
    int? id,
    String? pattern,
    String? merchantName,
    int? categoryId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MerchantRuleModel(
      id: id ?? this.id,
      pattern: pattern ?? this.pattern,
      merchantName: merchantName ?? this.merchantName,
      categoryId: categoryId ?? this.categoryId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'pattern': pattern.trim().toLowerCase(),
      'merchant_name': merchantName.trim(),
      'category_id': categoryId,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory MerchantRuleModel.fromMap(Map<String, dynamic> map) {
    return MerchantRuleModel(
      id: map['id'] as int?,
      pattern: map['pattern'] as String,
      merchantName: map['merchant_name'] as String,
      categoryId: map['category_id'] as int?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updated_at'] as int),
    );
  }
}
