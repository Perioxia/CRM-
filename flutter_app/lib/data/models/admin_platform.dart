import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

/// Models of `/api/platform/*`. Required keys are cast without a fallback, so a
/// response that lost one is shown as an error.

/// The server sends a tier number, not the plan's name.
String planName(int id) => switch (id) {
  1 => 'Starter',
  2 => 'Growth',
  3 => 'Enterprise',
  _ => 'Plan $id',
};

class PlatformMetrics {
  const PlatformMetrics({
    required this.companies,
    required this.users,
    required this.business,
    required this.plans,
  });

  /// Each is (English label, count).
  final List<(String, int)> companies;
  final List<(String, int)> users;
  final List<(String, int)> business;
  final List<({int planId, int count})> plans;

  factory PlatformMetrics.fromJson(Map<String, dynamic> json) {
    List<(String, int)> counts(String key, Map<String, String> labels) {
      final group = jsonObject(json[key]);
      return [
        for (final entry in labels.entries)
          (entry.value, group[entry.key] as int),
      ];
    }

    return PlatformMetrics(
      companies: counts('companies', const {
        'total': 'Total',
        'active': 'Active',
        'pending': 'Pending',
        'suspended': 'Suspended',
      }),
      users: counts('users', const {'total': 'Total', 'active': 'Active'}),
      business: counts('business_metrics', const {
        'leads': 'Leads',
        'clients': 'Clients',
        'tasks': 'Tasks',
        'invoices': 'Invoices',
      }),
      plans: jsonRows(
        json['plan_distribution'],
        (p) => (planId: p['plan_id'] as int, count: p['count'] as int),
      ),
    );
  }
}

/// A row of the companies or the pending-signups list. Only the former counts
/// users.
class PlatformCompany {
  const PlatformCompany({
    required this.id,
    required this.name,
    required this.status,
    required this.planId,
    this.userCount,
    this.requestedAt,
  });

  final int id;
  final String name;
  final String status;
  final int planId;
  final int? userCount;
  final DateTime? requestedAt;

  factory PlatformCompany.pending(Map<String, dynamic> json) => PlatformCompany(
    id: json['id'] as int,
    name: json['name'] as String,
    status: json['status'] as String,
    planId: json['plan_id'] as int,
    requestedAt: parseApiDate(json['requested_at']),
  );

  factory PlatformCompany.listed(Map<String, dynamic> json) => PlatformCompany(
    id: json['id'] as int,
    name: json['name'] as String,
    status: json['status'] as String,
    planId: json['plan_id'] as int,
    userCount: json['user_count'] as int,
    requestedAt: parseApiDate(json['requested_at']),
  );
}

class PlatformCompanyDetail {
  const PlatformCompanyDetail({
    required this.id,
    required this.name,
    required this.status,
    required this.planId,
    required this.statistics,
    this.createdAt,
    this.approvedAt,
  });

  final int id;
  final String name;
  final String status;
  final int planId;
  final List<(String, int)> statistics;
  final DateTime? createdAt;
  final DateTime? approvedAt;

  factory PlatformCompanyDetail.fromJson(Map<String, dynamic> json) {
    final stats = jsonObject(json['statistics']);
    return PlatformCompanyDetail(
      id: json['id'] as int,
      name: json['name'] as String,
      status: json['status'] as String,
      planId: json['plan_id'] as int,
      statistics: [
        ('Users', stats['users'] as int),
        ('Leads', stats['leads'] as int),
        ('Clients', stats['clients'] as int),
        ('Tasks', stats['tasks'] as int),
      ],
      createdAt: parseApiDate(json['created_at']),
      approvedAt: parseApiDate(json['approved_at']),
    );
  }
}

class PlatformPlan {
  const PlatformPlan({
    required this.name,
    required this.price,
    required this.currency,
    required this.maxUsers,
    required this.maxTeams,
    required this.isActive,
    this.maxStorageGb,
    this.maxApiRequests,
  });

  final String name;
  final num price;
  final String currency;
  final int maxUsers;
  final int maxTeams;
  final bool isActive;

  /// Null means unlimited.
  final int? maxStorageGb;
  final int? maxApiRequests;

  factory PlatformPlan.fromJson(Map<String, dynamic> json) => PlatformPlan(
    name: json['name'] as String,
    price: json['price_monthly'] as num,
    currency: json['currency'] as String,
    maxUsers: json['max_users'] as int,
    maxTeams: json['max_teams'] as int,
    isActive: json['is_active'] as bool,
    maxStorageGb: json['max_storage_gb'] as int?,
    maxApiRequests: json['max_api_requests_per_day'] as int?,
  );
}

class PlatformLog {
  const PlatformLog({
    required this.action,
    this.companyId,
    this.performedBy,
    this.time,
    this.ipAddress,
  });

  final String? ipAddress;
  final String action;
  final int? companyId;
  final String? performedBy;
  final DateTime? time;

  factory PlatformLog.fromJson(Map<String, dynamic> json) => PlatformLog(
    action: json['action'] as String,
    companyId: json['company_id'] as int?,
    performedBy: json['performed_by'] as String?,
    time: parseApiDate(json['timestamp']),
    ipAddress: json['ip_address'] as String?,
  );
}

class PlatformOperator {
  const PlatformOperator({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
  });

  final int id;
  final String email;
  final String name;
  final String role;

  factory PlatformOperator.fromJson(Map<String, dynamic> json) =>
      PlatformOperator(
        id: json['id'] as int,
        email: json['email'] as String,
        name: json['full_name'] as String,
        role: json['role'] as String,
      );
}
