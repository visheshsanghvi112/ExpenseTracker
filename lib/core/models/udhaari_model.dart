// lib/core/models/udhaari_model.dart

class UdhaariType {
  static const String given = 'given'; // Money lent (Maine Diye) -> You will get
  static const String taken = 'taken'; // Money borrowed (Mujhe Mile / Udhaar Liya) -> You have to give
}

class UdhaariModel {
  final int? id;
  final String personName;
  final String? phoneNumber;
  final double amount;
  final String type; // 'given' | 'taken'
  final DateTime date;
  final DateTime? dueDate;
  final String? note;
  final bool isSettled;
  final DateTime? settledDate;
  final DateTime createdAt;

  const UdhaariModel({
    this.id,
    required this.personName,
    this.phoneNumber,
    required this.amount,
    required this.type,
    required this.date,
    this.dueDate,
    this.note,
    this.isSettled = false,
    this.settledDate,
    required this.createdAt,
  });

  bool get isGiven => type == UdhaariType.given;
  bool get isTaken => type == UdhaariType.taken;

  UdhaariModel copyWith({
    int? id,
    String? personName,
    String? phoneNumber,
    double? amount,
    String? type,
    DateTime? date,
    DateTime? dueDate,
    String? note,
    bool? isSettled,
    DateTime? settledDate,
    DateTime? createdAt,
  }) {
    return UdhaariModel(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      date: date ?? this.date,
      dueDate: dueDate ?? this.dueDate,
      note: note ?? this.note,
      isSettled: isSettled ?? this.isSettled,
      settledDate: settledDate ?? this.settledDate,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'person_name': personName,
      'phone_number': phoneNumber,
      'amount': amount,
      'type': type,
      'date': date.millisecondsSinceEpoch,
      'due_date': dueDate?.millisecondsSinceEpoch,
      'note': note,
      'is_settled': isSettled ? 1 : 0,
      'settled_date': settledDate?.millisecondsSinceEpoch,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory UdhaariModel.fromMap(Map<String, dynamic> map) {
    return UdhaariModel(
      id: map['id'] as int?,
      personName: map['person_name'] as String,
      phoneNumber: map['phone_number'] as String?,
      amount: (map['amount'] as num).toDouble(),
      type: map['type'] as String,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int),
      dueDate: map['due_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['due_date'] as int)
          : null,
      note: map['note'] as String?,
      isSettled: (map['is_settled'] as int? ?? 0) == 1,
      settledDate: map['settled_date'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['settled_date'] as int)
          : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }
}
