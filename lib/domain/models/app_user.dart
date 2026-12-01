class AppUser {
  const AppUser({
    required this.id,
    required this.realName,
    required this.email,
    this.role = 'user',
  });

  final String id;
  final String realName;
  final String email;
  final String role;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? json['uid'] ?? '').toString(),
      realName: (json['realName'] ?? json['real_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'user').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'realName': realName,
      'email': email,
      'role': role,
    };
  }
}
