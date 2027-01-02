import 'package:perioxia_crm/core/format/format.dart';

class TimelineEntry {
  const TimelineEntry({
    required this.id,
    required this.kind,
    required this.title,
    this.body,
    this.occurredAt,
  });

  final String id;
  final String kind;
  final String title;
  final String? body;
  final DateTime? occurredAt;

  factory TimelineEntry.fromJson(Map<String, dynamic> json) => TimelineEntry(
    id: json['id'] as String,
    kind: json['kind'] as String,
    title: json['title'] as String,
    body: json['body'] as String?,
    occurredAt: parseApiDate(json['occurred_at']),
  );
}

class Meeting {
  const Meeting({
    required this.id,
    required this.subject,
    required this.status,
    this.startsAt,
    this.location,
  });

  final int id;
  final String subject;
  final String status;
  final DateTime? startsAt;
  final String? location;

  factory Meeting.fromJson(Map<String, dynamic> json) => Meeting(
    id: json['id'] as int,
    subject: json['subject'] as String,
    status: json['status'] as String,
    startsAt: parseApiDate(json['starts_at']),
    location: json['location'] as String?,
  );
}

class CallEntry {
  const CallEntry({
    required this.id,
    required this.direction,
    this.durationSeconds,
    this.outcome,
    this.notes,
    this.loggedAt,
  });

  final int id;
  final String direction;
  final int? durationSeconds;
  final String? outcome;
  final String? notes;
  final DateTime? loggedAt;

  factory CallEntry.fromJson(Map<String, dynamic> json) => CallEntry(
    id: json['id'] as int,
    direction: json['direction'] as String,
    durationSeconds: json['duration_seconds'] as int?,
    outcome: json['outcome'] as String?,
    notes: json['notes'] as String?,
    loggedAt: parseApiDate(json['logged_at']),
  );
}

class EmailEntry {
  const EmailEntry({
    required this.id,
    this.subject,
    this.body,
    this.direction,
    this.status,
    this.createdAt,
    this.fromEmail,
  });

  final int id;
  final String? fromEmail;
  final String? subject;
  final String? body;
  final String? direction;
  final String? status;
  final DateTime? createdAt;

  factory EmailEntry.fromJson(Map<String, dynamic> json) => EmailEntry(
    id: json['id'] as int,
    subject: json['subject'] as String?,
    body: json['body'] as String?,
    direction: json['direction'] as String?,
    status: json['status'] as String?,
    createdAt: parseApiDate(json['created_at']),
    fromEmail: json['from_email'] as String?,
  );
}

class WhatsAppEntry {
  const WhatsAppEntry({
    required this.id,
    required this.direction,
    this.body,
    this.toPhone,
    this.status,
    this.error,
    this.createdAt,
    this.mediaUrl,
    this.mediaName,
  });

  final int id;
  final String direction;
  final String? body;
  final String? mediaUrl;
  final String? mediaName;
  final String? toPhone;
  final String? status;
  final String? error;
  final DateTime? createdAt;

  factory WhatsAppEntry.fromJson(Map<String, dynamic> json) => WhatsAppEntry(
    id: json['id'] as int,
    direction: json['direction'] as String,
    body: json['body'] as String?,
    toPhone: json['to_phone'] as String?,
    status: json['status'] as String?,
    error: json['error'] as String?,
    createdAt: parseApiDate(json['created_at']),
    mediaUrl: json['media_url'] as String?,
    mediaName: json['media_name'] as String?,
  );
}
