class ProfileModel {
  final String id;
  String? username;
  String? fullName;
  String? phone;
  String? avatarUrl;

  ProfileModel({
    required this.id,
    this.username,
    this.fullName,
    this.phone,
    this.avatarUrl,
  });

  factory ProfileModel.fromMap(Map<String, dynamic> m) {
    return ProfileModel(
      id: m['id'] as String,
      username: m['username'] as String?,
      fullName: m['full_name'] as String?,
      phone: m['phone'] as String?,
      avatarUrl: m['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toUpdateMap() {
    return {
      if (username != null) 'username': username,
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      'updated_at': DateTime.now().toIso8601String(),
    };
  }
}
