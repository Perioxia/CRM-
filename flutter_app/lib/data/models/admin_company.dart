import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

/// Models of `/api/admin/*`. Required keys are cast without a fallback, so a
/// response that lost one is shown as an error.

class AdminDashboard {
  const AdminDashboard({
    required this.stats,
    required this.actions,
    required this.activity,
  });

  final List<({String label, String value, String route})> stats;
  final List<({String title, String link})> actions;
  final List<({String action, String entity, DateTime? time})> activity;

  factory AdminDashboard.fromJson(Map<String, dynamic> json) => AdminDashboard(
    stats: jsonRows(
      json['stats'],
      (s) => (
        label: s['label'] as String,
        value: s['value'] as String,
        route: s['route'] as String,
      ),
    ),
    actions: jsonRows(
      json['action_required'],
      (a) => (title: a['title'] as String, link: a['link'] as String),
    ),
    activity: jsonRows(
      json['recent_activity'],
      (a) => (
        action: a['action'] as String,
        entity: a['entity'] as String,
        time: parseApiDate(a['time']),
      ),
    ),
  );
}

/// A row of `GET /api/admin/users`, where `id` is the printed employee code.
class AdminUser {
  const AdminUser({
    required this.id,
    required this.code,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.team,
    this.phone,
    this.joinedAt,
    this.lastActive,
  });

  final String? phone;
  final String? joinedAt;
  final String? lastActive;
  final int id;
  final String code;
  final String name;
  final String email;
  final String role;
  final String status;
  final String? team;

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['user_id'] as int,
    code: json['id'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    role: (json['role'] as String).toLowerCase(),
    status: (json['status'] as String).toLowerCase(),
    team: json['team'] as String?,
    phone: json['phone'] as String?,
    joinedAt: json['joined_at'] as String?,
    lastActive: json['last_active'] as String?,
  );
}

/// `GET /api/admin/users/{id}`.
class AdminUserDetail {
  const AdminUserDetail({
    required this.id,
    required this.code,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.phone,
    this.teamId,
    this.teamName,
    this.createdAt,
    this.twilioNumber,
    this.ringMobile = true,
  });

  final String? twilioNumber;

  /// Unset on the server means yes.
  final bool ringMobile;

  final int id;
  final String code;
  final String name;
  final String email;
  final String role;
  final String status;
  final String? phone;
  final int? teamId;
  final String? teamName;
  final DateTime? createdAt;

  factory AdminUserDetail.fromJson(Map<String, dynamic> json) =>
      AdminUserDetail(
        id: json['id'] as int,
        code: json['formatted_id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        role: (json['role'] as String).toLowerCase(),
        status: (json['status'] as String).toLowerCase(),
        phone: json['phone'] as String?,
        teamId: json['team_id'] as int?,
        teamName: json['team'] as String?,
        createdAt: parseApiDate(json['created_at']),
        twilioNumber: json['twilio_phone_number'] as String?,
        ringMobile: json['twilio_ring_mobile'] as bool? ?? true,
      );
}

({int id, String name})? _manager(Object? raw) {
  if (raw == null) return null;
  final json = jsonObject(raw);
  return (id: json['id'] as int, name: json['name'] as String);
}

class AdminTeam {
  const AdminTeam({
    required this.id,
    required this.name,
    required this.memberCount,
    this.managerName,
  });

  final int id;
  final String name;
  final int memberCount;
  final String? managerName;

  factory AdminTeam.fromJson(Map<String, dynamic> json) => AdminTeam(
    id: json['id'] as int,
    name: json['name'] as String,
    memberCount: json['member_count'] as int,
    managerName: _manager(json['manager'])?.name,
  );
}

class TeamPerson {
  const TeamPerson({required this.id, required this.name, required this.role});

  final int id;
  final String name;
  final String role;

  factory TeamPerson.fromJson(Map<String, dynamic> json) => TeamPerson(
    id: json['id'] as int,
    name: json['name'] as String,
    role: json['role'] as String,
  );
}

/// A team with its people, from `/admin/teams/{id}` or `/admin/hierarchy`.
/// The hierarchy lists the manager apart from [members].
class AdminTeamDetail {
  const AdminTeamDetail({
    required this.id,
    required this.name,
    required this.memberCount,
    required this.members,
    this.managerId,
    this.managerName,
  });

  final int id;
  final String name;
  final int memberCount;
  final List<TeamPerson> members;
  final int? managerId;
  final String? managerName;

  factory AdminTeamDetail.fromJson(Map<String, dynamic> json) {
    final manager = _manager(json['manager']);
    return AdminTeamDetail(
      id: json['id'] as int,
      name: json['name'] as String,
      memberCount: json['member_count'] as int,
      members: jsonRows(json['members'], TeamPerson.fromJson),
      managerId: manager?.id,
      managerName: manager?.name,
    );
  }
}

class PendingSignup {
  const PendingSignup({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.requestedAt,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final DateTime? requestedAt;

  factory PendingSignup.fromJson(Map<String, dynamic> json) => PendingSignup(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String,
    role: json['role'] as String,
    requestedAt: parseApiDate(json['requested_at']),
  );
}

class TransferRequest {
  const TransferRequest({
    required this.id,
    required this.userName,
    required this.targetTeam,
    this.currentTeam,
    this.requestedBy,
    this.reason,
    this.createdAt,
  });

  final int id;
  final String userName;
  final String targetTeam;
  final String? currentTeam;
  final String? requestedBy;
  final String? reason;
  final DateTime? createdAt;

  factory TransferRequest.fromJson(Map<String, dynamic> json) {
    String? field(String object, String key) {
      final value = json[object];
      return value == null ? null : jsonObject(value)[key] as String;
    }

    return TransferRequest(
      id: json['id'] as int,
      userName: field('target_user', 'full_name')!,
      targetTeam: field('target_team', 'name')!,
      currentTeam: field('current_team', 'name'),
      requestedBy: field('requested_by', 'full_name'),
      reason: json['reason'] as String?,
      createdAt: parseApiDate(json['created_at']),
    );
  }
}

class Invite {
  const Invite({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.status,
    this.teamName,
    this.expiresAt,
  });

  final int id;
  final String email;
  final String name;
  final String role;
  final String status;
  final String? teamName;
  final DateTime? expiresAt;

  factory Invite.fromJson(Map<String, dynamic> json) => Invite(
    id: json['id'] as int,
    email: json['email'] as String,
    name: json['full_name'] as String,
    role: json['role'] as String,
    status: json['status'] as String,
    teamName: json['team_name'] as String?,
    expiresAt: parseApiDate(json['expires_at']),
  );
}

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.admin,
    required this.action,
    required this.entity,
    this.time,
    this.before,
    this.after,
  });

  final int id;
  final String admin;
  final String action;
  final String entity;
  final DateTime? time;
  final String? before;
  final String? after;

  factory AuditEntry.fromJson(Map<String, dynamic> json) => AuditEntry(
    id: json['id'] as int,
    admin: json['admin'] as String,
    action: json['action'] as String,
    entity: json['entity'] as String,
    time: parseApiDate(json['timestamp']),
    before: json['before'] as String?,
    after: json['after'] as String?,
  );
}

/// The text fields of `/api/admin/settings` that this app edits, in form order.
const companyTextFields = <String, String>{
  'company_name': 'Company Name',
  'address': 'Address',
  'gst_number': 'GSTIN',
  'pan': 'PAN',
  'cin': 'CIN',
  'state': 'State',
  'state_code': 'State code',
  'contact_phone': 'Contact phone',
  'contact_email': 'Contact email',
  'bank_account_name': 'A/c holder name',
  'bank_name': 'Bank name',
  'bank_account_number': 'A/c number',
  'bank_ifsc': 'IFSC',
  'invoice_prefix': 'Invoice Prefix',
  'payment_terms': 'Default Payment Terms',
};

class CompanySettings {
  const CompanySettings({
    required this.text,
    required this.taxRate,
    required this.quoteValidityDays,
    required this.taskReminders,
    required this.followupAlerts,
    required this.leadStages,
    required this.lostReasons,
  });

  /// Keyed like [companyTextFields]; an unset value is empty.
  final Map<String, String> text;
  final num taxRate;
  final int quoteValidityDays;
  final bool taskReminders;
  final bool followupAlerts;
  final List<String> leadStages;
  final List<String> lostReasons;

  factory CompanySettings.fromJson(Map<String, dynamic> json) {
    String text(String key) {
      if (!json.containsKey(key)) throw FormatException('Missing $key');
      return json[key] as String? ?? '';
    }

    return CompanySettings(
      text: {for (final key in companyTextFields.keys) key: text(key)},
      taxRate: json['tax_rate'] as num,
      quoteValidityDays: json['quote_validity_days'] as int,
      taskReminders: json['task_reminders_enabled'] as bool,
      followupAlerts: json['followup_alerts_enabled'] as bool,
      leadStages: List<String>.from(json['lead_stages'] as List),
      lostReasons: List<String>.from(json['lost_reasons'] as List),
    );
  }
}
