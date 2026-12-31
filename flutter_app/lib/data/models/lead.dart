import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';

/// The three statuses the screens show. Older rows carry pipeline names, which
/// all mean the lead is still being worked (frontend/lib/leadStatus.js).
String normalizeLeadStatus(Object? raw) {
  final text = raw?.toString().trim() ?? '';
  return switch (text.toLowerCase().replaceFirst('leadstatus.', '')) {
    '' ||
    'active' ||
    'new' ||
    'contacted' ||
    'qualified' ||
    'proposal' => 'Active',
    'converted' => 'Converted',
    'lost' || 'lost client' || 'lost_client' => 'Lost',
    _ => text,
  };
}

/// A row of `GET /api/leads`.
class Lead {
  const Lead({
    required this.id,
    required this.name,
    required this.status,
    this.email,
    this.phone,
    this.company,
    this.source,
    this.assignedToId,
    this.assignedToName,
    this.teamName,
    this.createdAt,
    this.lastContactedAt,
    this.lastResponseAt,
    this.nextTask,
    this.score,
  });

  final int id;
  final String name;
  final String status;
  final String? email;
  final String? phone;
  final String? company;
  final String? source;
  final int? assignedToId;
  final String? assignedToName;
  final String? teamName;
  final DateTime? createdAt;
  final DateTime? lastContactedAt;
  final DateTime? lastResponseAt;
  final DateTime? nextTask;
  final int? score;

  factory Lead.fromJson(Map<String, dynamic> json) => Lead(
    id: json['id'] as int,
    name: json['name'] as String,
    status: normalizeLeadStatus(json['status'] as String),
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    company: json['company'] as String?,
    source: json['source'] as String?,
    assignedToId: json['assigned_to_id'] as int?,
    assignedToName: json['assigned_to_name'] as String?,
    teamName: json['team_name'] as String?,
    createdAt: parseApiDate(json['created_at']),
    lastContactedAt: parseApiDate(json['last_contacted_at']),
    lastResponseAt: parseApiDate(json['last_response_at']),
    nextTask: parseApiDate(json['next_task']),
    score: json['score'] as int?,
  );
}

class LeadTask {
  const LeadTask({
    required this.id,
    required this.title,
    required this.status,
    this.priority,
    this.dueDate,
  });

  final int id;
  final String title;
  final String status;
  final String? priority;
  final String? dueDate;

  bool get isCompleted => status == 'Completed';

  factory LeadTask.fromJson(Map<String, dynamic> json) => LeadTask(
    id: json['id'] as int,
    title: json['title'] as String,
    status: json['status'] as String,
    priority: json['priority'] as String?,
    dueDate: json['due_date'] as String?,
  );
}

class LeadNote {
  const LeadNote({
    required this.id,
    required this.content,
    this.author,
    this.createdAt,
  });

  final int id;
  final String content;
  final String? author;
  final DateTime? createdAt;

  factory LeadNote.fromJson(Map<String, dynamic> json) => LeadNote(
    id: json['id'] as int,
    content: json['content'] as String,
    author: json['created_by_name'] as String?,
    createdAt: parseApiDate(json['created_at']),
  );
}

/// `GET /api/leads/{id}`.
class LeadDetail {
  const LeadDetail({
    required this.id,
    required this.name,
    required this.status,
    required this.tasks,
    required this.notes,
    required this.tags,
    this.email,
    this.phone,
    this.company,
    this.source,
    this.serviceType,
    this.initialNote,
    this.assignedToId,
    this.assigneeName,
    this.assigneeActive,
    this.createdByRole,
    this.convertedClientId,
    this.createdAt,
    this.score,
    this.website,
    this.industry,
    this.linkedinUrl,
    this.enrichedAt,
    this.customFields = const {},
  });

  final int id;
  final String name;
  final String status;
  final String? email;
  final String? phone;
  final String? company;
  final String? source;
  final String? serviceType;
  final String? website;
  final String? industry;
  final String? linkedinUrl;

  /// Set once the company details were filled from the domain.
  final DateTime? enrichedAt;

  /// Custom field key to its stored value.
  final Map<String, String?> customFields;

  /// The note typed when the lead came in, apart from the notes added later.
  final String? initialNote;
  final int? assignedToId;
  final String? assigneeName;
  final bool? assigneeActive;
  final String? createdByRole;
  final int? convertedClientId;
  final DateTime? createdAt;
  final int? score;
  final List<LeadTask> tasks;
  final List<LeadNote> notes;
  final List<String> tags;

  bool get isOpen => assignedToId == null;

  factory LeadDetail.fromJson(Map<String, dynamic> json) => LeadDetail(
    id: json['id'] as int,
    name: json['name'] as String,
    status: normalizeLeadStatus(json['status'] as String),
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    company: json['company'] as String?,
    source: json['source'] as String?,
    serviceType: json['service_type'] as String?,
    initialNote: json['notes'] as String?,
    assignedToId: json['assigned_to_id'] as int?,
    assigneeName: json['assignee'] as String?,
    assigneeActive: json['assignee_active'] as bool?,
    createdByRole: json['created_by_role'] as String?,
    convertedClientId: json['converted_client_id'] as int?,
    createdAt: parseApiDate(json['created_at']),
    score: json['score'] as int?,
    website: json['website'] as String?,
    industry: json['industry'] as String?,
    linkedinUrl: json['linkedin_url'] as String?,
    enrichedAt: parseApiDate(json['enriched_at']),
    customFields: customValues(json['custom_fields']),
    tasks: jsonRows(json['tasks'], LeadTask.fromJson),
    notes: jsonRows(json['notes_list'], LeadNote.fromJson),
    tags: [for (final tag in json['tags'] as List) tag as String],
  );
}

/// A sales executive a lead or task can go to.
class Teammate {
  const Teammate({required this.id, required this.name});

  final int id;
  final String name;

  factory Teammate.fromJson(Map<String, dynamic> json) => Teammate(
    id: json['id'] as int,
    name: (json['full_name'] ?? json['email']) as String,
  );
}

class TrashedLead {
  const TrashedLead({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.deletedAt,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final DateTime? deletedAt;

  factory TrashedLead.fromJson(Map<String, dynamic> json) => TrashedLead(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    deletedAt: parseApiDate(json['deleted_at']),
  );
}

class DuplicateLead {
  const DuplicateLead({
    required this.id,
    required this.name,
    this.email,
    this.phone,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;

  factory DuplicateLead.fromJson(Map<String, dynamic> json) => DuplicateLead(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String?,
    phone: json['phone'] as String?,
  );
}

class ScoreRule {
  const ScoreRule({
    required this.field,
    required this.operator,
    required this.points,
    required this.matched,
    this.value,
  });

  final String field;
  final String operator;
  final String? value;
  final int points;
  final bool matched;

  factory ScoreRule.fromJson(Map<String, dynamic> json) => ScoreRule(
    field: json['field'] as String,
    operator: json['operator'] as String,
    value: json['value']?.toString(),
    points: (json['points'] as num).toInt(),
    matched: json['matched'] as bool,
  );
}

class LeadScore {
  const LeadScore({required this.score, required this.breakdown});

  final int score;
  final List<ScoreRule> breakdown;

  factory LeadScore.fromJson(Map<String, dynamic> json) => LeadScore(
    score: (json['score'] as num).toInt(),
    breakdown: jsonRows(json['breakdown'], ScoreRule.fromJson),
  );
}
