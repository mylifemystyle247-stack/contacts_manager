class Contact {
  final String id; // Local UUID (primary key)
  final int? remoteId; // dummyjson.com user id, if synced
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String avatarUrl;
  final String syncStatus; // 'synced' | 'pending' | 'failed'
  final bool isDeleted;
  final int updatedAt; // Epoch ms

  const Contact({
    required this.id,
    this.remoteId,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.avatarUrl,
    this.syncStatus = 'synced',
    this.isDeleted = false,
    required this.updatedAt,
  });

  String get fullName => '$firstName $lastName'.trim();

  Contact copyWith({
    String? id,
    int? remoteId,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? avatarUrl,
    String? syncStatus,
    bool? isDeleted,
    int? updatedAt,
  }) {
    return Contact(
      id: id ?? this.id,
      remoteId: remoteId ?? this.remoteId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      syncStatus: syncStatus ?? this.syncStatus,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'remote_id': remoteId,
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone': phone,
        'avatar_url': avatarUrl,
        'sync_status': syncStatus,
        'is_deleted': isDeleted ? 1 : 0,
        'updated_at': updatedAt,
      };

  factory Contact.fromMap(Map<String, Object?> map) => Contact(
        id: map['id'] as String,
        remoteId: map['remote_id'] as int?,
        firstName: (map['first_name'] as String?) ?? '',
        lastName: (map['last_name'] as String?) ?? '',
        email: (map['email'] as String?) ?? '',
        phone: (map['phone'] as String?) ?? '',
        avatarUrl: (map['avatar_url'] as String?) ?? '',
        syncStatus: (map['sync_status'] as String?) ?? 'synced',
        isDeleted: ((map['is_deleted'] as int?) ?? 0) == 1,
        updatedAt: (map['updated_at'] as int?) ?? 0,
      );

  factory Contact.fromDummyJson(Map<String, dynamic> json, String localId) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Contact(
      id: localId,
      remoteId: json['id'] as int?,
      firstName: (json['firstName'] as String?) ?? '',
      lastName: (json['lastName'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      avatarUrl: (json['image'] as String?) ?? '',
      syncStatus: 'synced',
      isDeleted: false,
      updatedAt: now,
    );
  }
}
