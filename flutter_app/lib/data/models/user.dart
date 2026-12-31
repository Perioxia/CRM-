class User {
  final int id;
  final String email;
  final String fullName;
  final String role;
  final String? status;
  final String? phone;
  final int? companyId;
  final int? teamId;

  /// Changes here do not reach the live data.
  final bool isSandbox;

  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.status,
    this.phone,
    this.companyId,
    this.teamId,
    this.isSandbox = false,
  });

  bool get isSales => role == 'sales';
  bool get isManager => role == 'manager';
  bool get isMD => role == 'md';
  bool get isPurchase => role == 'purchase';
  bool get isAdmin => role == 'admin';

  /// Company-scoped administrator (uses `/api/admin/*` for their company).
  bool get isCompanyAdmin => role == 'admin' && companyId != null;

  /// Platform operator (`admin` with no company) — full tenant scope on backend.
  bool get isPlatformAdmin => role == 'admin' && companyId == null;

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as int,
        email: json['email'] as String,
        fullName: json['full_name'] as String,
        role: _roleString(json['role']),
        status: json['status']?.toString(),
        phone: json['phone'] as String?,
        companyId: json['company_id'] as int?,
        teamId: json['team_id'] as int?,
        // Only the profile response carries it.
        isSandbox: json['is_sandbox'] == true,
      );

  static String _roleString(dynamic role) {
    if (role is String) return role;
    if (role is Map && role.containsKey('value')) return role['value'] as String;
    return role.toString();
  }
}
