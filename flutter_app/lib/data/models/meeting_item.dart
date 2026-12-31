import 'package:perioxia_crm/core/format/format.dart';

class MeetingItem {
  final int id;
  final String subject;
  final String status;
  final DateTime? startsAt;
  final String? location;
  final int? leadId;
  final String? leadName;

  const MeetingItem({
    required this.id,
    required this.subject,
    required this.status,
    this.startsAt,
    this.location,
    this.leadId,
    this.leadName,
  });

  bool get isScheduled => status.toLowerCase() == 'scheduled';

  factory MeetingItem.fromJson(Map<String, dynamic> json) => MeetingItem(
    id: json['id'] as int,
    subject: json['subject'] as String,
    status: json['status'] as String,
    startsAt: parseApiDate(json['starts_at']),
    location: json['location'] as String?,
    leadId: json['lead_id'] as int?,
    leadName: json['lead_name'] as String?,
  );
}

/// Counts from `/api/meetings/summary`.
class MeetingSummary {
  const MeetingSummary({
    required this.today,
    required this.upcoming,
    required this.overdue,
    required this.completedWeek,
    required this.cancelledWeek,
    required this.totalScheduled,
  });

  factory MeetingSummary.fromJson(Map<String, dynamic> json) => MeetingSummary(
    today: json['today'] as int,
    upcoming: json['upcoming'] as int,
    overdue: json['overdue'] as int,
    completedWeek: json['completed_week'] as int,
    cancelledWeek: json['cancelled_week'] as int,
    totalScheduled: json['total_scheduled'] as int,
  );

  final int today;
  final int upcoming;
  final int overdue;
  final int completedWeek;
  final int cancelledWeek;
  final int totalScheduled;
}
