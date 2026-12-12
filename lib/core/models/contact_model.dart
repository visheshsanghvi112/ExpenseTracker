// lib/core/models/contact_model.dart

class ContactModel {
  final int? id;
  final String name;
  final String? phone;
  final bool isPinned;
  final DateTime createdAt;

  const ContactModel({
    this.id,
    required this.name,
    this.phone,
    this.isPinned = false,
    required this.createdAt,
  });

  ContactModel copyWith({
    int? id,
    String? name,
    String? phone,
    bool clearPhone = false,
    bool? isPinned,
    DateTime? createdAt,
  }) {
    return ContactModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: clearPhone ? null : (phone ?? this.phone),
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name.trim(),
      'phone': (phone != null && phone!.trim().isNotEmpty) ? phone!.trim() : null,
      'is_pinned': isPinned ? 1 : 0,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory ContactModel.fromMap(Map<String, dynamic> map) {
    return ContactModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: map['phone'] as String?,
      isPinned: (map['is_pinned'] as int? ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }
}
