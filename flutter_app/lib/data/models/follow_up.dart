import 'package:perioxia_crm/core/format/format.dart';

enum FollowUpGroup { overdue, today, upcoming, completed }

/// A row of `GET /api/follow-ups`.
class FollowUp {
  const FollowUp({
    required this.id,
    required this.leadId,
    required this.status,
    this.leadName,
    this.scheduledDate,
    this.scheduledTime,
    this.notes,
    this.channel,
  });

  final int id;
  final int leadId;
  final String status;

  /// `Name - Company`.
  final String? leadName;
  final DateTime? scheduledDate;

  /// `11:30 AM`.
  final String? scheduledTime;
  final String? notes;

  /// `call`, `whatsapp` and the like, when a cadence set one.
  final String? channel;

  bool get isPending => status == 'Pending';

  FollowUpGroup group(DateTime now) {
    if (!isPending) return FollowUpGroup.completed;
    final date = scheduledDate;
    if (date == null) return FollowUpGroup.upcoming;
    final today = DateTime(now.year, now.month, now.day);
    if (date.isBefore(today)) return FollowUpGroup.overdue;
    return date == today ? FollowUpGroup.today : FollowUpGroup.upcoming;
  }

  factory FollowUp.fromJson(Map<String, dynamic> json) => FollowUp(
    id: json['id'] as int,
    leadId: json['lead_id'] as int,
    status: json['status'] as String,
    // Servers before the fix sent a lead without a company as "Name - None".
    leadName: (json['lead_name'] as String?)?.replaceFirst(
      RegExp(r' - (None)?$'),
      '',
    ),
    scheduledDate: parseApiDate(json['scheduled_date']),
    scheduledTime: json['scheduled_time'] as String?,
    notes: json['notes'] as String?,
    channel: json['channel'] as String?,
  );
}
