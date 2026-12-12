// lib/core/models/udhaari_model.dart

class UdhaariType {
  static const String given = 'given'; // Money lent (Maine Diye) -> You will get
  static const String taken = 'taken'; // Money borrowed (Mujhe Mile) -> You have to give
}

class UdhaariModel {
  final int? id;
  final int? contactId;
  final String personName;
  final String? phoneNumber;
  final int? sourceTransactionId;
  final int amountPaise;
  final String type; // 'given' | 'taken'
  final DateTime date;
  final DateTime? dueDate;
  final String? note;
  final DateTime createdAt;

  UdhaariModel({
    this.id,
    this.contactId,
    required this.personName,
    this.phoneNumber,
    this.sourceTransactionId,
    int? amountPaise,
    double? amount,
    required this.type,
    required this.date,
    this.dueDate,
    this.note,
    required this.createdAt,
  }) : amountPaise = amountPaise ?? (amount != null ? (amount * 100).round() : 0);

  double get amount => amountPaise / 100.0;
  bool get isGiven => type == UdhaariType.given;
  bool get isTaken => type == UdhaariType.taken;

  UdhaariModel copyWith({
    int? id,
    int? contactId,
    String? personName,
    String? phoneNumber,
    int? sourceTransactionId,
    bool clearSourceTransaction = false,
    int? amountPaise,
    double? amount,
    String? type,
    DateTime? date,
    DateTime? dueDate,
    bool clearDueDate = false,
    String? note,
    DateTime? createdAt,
  }) {
    return UdhaariModel(
      id: id ?? this.id,
      contactId: contactId ?? this.contactId,
      personName: personName ?? this.personName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      sourceTransactionId: clearSourceTransaction
          ? null
          : (sourceTransactionId ?? this.sourceTransactionId),
      amountPaise: amountPaise ??
          (amount != null ? (amount * 100).round() : this.amountPaise),
      type: type ?? this.type,
      date: date ?? this.date,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'contact_id': contactId,
      'source_transaction_id': sourceTransactionId,
      'amount_paise': amountPaise,
      'type': type,
      'date': date.millisecondsSinceEpoch,
      'due_date': dueDate?.millisecondsSinceEpoch,
      'note': note,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory UdhaariModel.fromMap(Map<String, dynamic> map) {
    final paise = map['amount_paise'] != null
        ? (map['amount_paise'] as num).toInt()
        : (((map['amount'] as num?)?.toDouble() ?? 0.0) * 100).round();
    return UdhaariModel(
      id: map['id'] as int?,
      contactId: (map['contact_id'] as num?)?.toInt(),
      personName: (map['person_name'] as String?) ?? 'Unknown',
      phoneNumber: map['phone_number'] as String?,
      sourceTransactionId: (map['source_transaction_id'] as num?)?.toInt(),
      amountPaise: paise,
      type: map['type'] as String,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      dueDate: map['due_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['due_date'] as int)
          : null,
      note: map['note'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }
}
