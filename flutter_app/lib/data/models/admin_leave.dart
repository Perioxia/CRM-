/// A row of `GET /api/leaves`. The dates are calendar days, `YYYY-MM-DD`.
class Leave {
  const Leave({
    required this.id,
    required this.userId,
    required this.userName,
    required this.from,
    required this.to,
    required this.status,
    this.reason,
  });

  final int id;
  final int userId;
  final String userName;
  final String from;
  final String to;

  /// `Pending`, `Approved` or `Rejected`.
  final String status;
  final String? reason;

  factory Leave.fromJson(Map<String, dynamic> json) => Leave(
    id: json['id'] as int,
    userId: json['user_id'] as int,
    userName: json['user_name'] as String,
    from: json['from_date'] as String,
    to: json['to_date'] as String,
    status: json['status'] as String,
    reason: json['reason'] as String?,
  );
}
