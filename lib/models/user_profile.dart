class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.avatar,
    this.provider = 'email',
  });

  final String uid;
  final String name;
  final String email;
  final String? avatar;
  final String provider;

  String get initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'S';
    return trimmed[0].toUpperCase();
  }

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'Mahasiswa' : parts.first;
  }

  UserProfile copyWith({
    String? uid,
    String? name,
    String? email,
    String? avatar,
    bool clearAvatar = false,
    String? provider,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      avatar: clearAvatar ? null : (avatar ?? this.avatar),
      provider: provider ?? this.provider,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'avatar': avatar,
      'provider': provider,
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      uid: (json['uid'] as String?) ?? 'local-user',
      name: (json['name'] as String?) ?? 'Pengguna Sleeply',
      email: (json['email'] as String?) ?? '',
      avatar: json['avatar'] as String?,
      provider: (json['provider'] as String?) ?? 'email',
    );
  }
}
