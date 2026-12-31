import 'package:perioxia_crm/data/models/sales_json.dart';

/// Models of the company setup endpoints. Required keys are cast without a
/// fallback, so a response that lost one is shown as an error.

class ApiKeyInfo {
  const ApiKeyInfo({
    required this.id,
    required this.name,
    required this.prefix,
    required this.access,
    this.lastUsedAt,
  });

  final int id;
  final String name;
  final String prefix;
  final String access;
  final String? lastUsedAt;

  factory ApiKeyInfo.fromJson(Map<String, dynamic> json) => ApiKeyInfo(
    id: json['id'] as int,
    name: json['name'] as String,
    prefix: json['prefix'] as String,
    access: json['access'] as String,
    lastUsedAt: json['last_used_at'] as String?,
  );
}

class WebhookEndpoint {
  const WebhookEndpoint({required this.id, required this.url, this.events});

  final int id;
  final String url;

  /// Null means every event.
  final List<String>? events;

  factory WebhookEndpoint.fromJson(Map<String, dynamic> json) =>
      WebhookEndpoint(
        id: json['id'] as int,
        url: json['url'] as String,
        events: json['events'] == null
            ? null
            : List<String>.from(json['events'] as List),
      );
}

class SamlConfig {
  const SamlConfig({
    required this.companyCode,
    required this.certificateSet,
    required this.enabled,
    this.idpEntityId,
    this.idpSsoUrl,
    this.acsUrl,
    this.spEntityId,
  });

  final String companyCode;
  final bool certificateSet;
  final bool enabled;
  final String? idpEntityId;
  final String? idpSsoUrl;
  final String? acsUrl;
  final String? spEntityId;

  factory SamlConfig.fromJson(Map<String, dynamic> json) => SamlConfig(
    companyCode: json['company_code'] as String,
    certificateSet: json['certificate_set'] as bool,
    enabled: json['enabled'] as bool,
    idpEntityId: json['idp_entity_id'] as String?,
    idpSsoUrl: json['idp_sso_url'] as String?,
    acsUrl: json['acs_url'] as String?,
    spEntityId: json['sp_entity_id'] as String?,
  );
}

class AccountingState {
  const AccountingState({
    required this.status,
    required this.live,
    required this.items,
    this.provider,
    this.lastError,
    this.tallyUrl,
    this.tallyCompany,
  });

  final String status;
  final bool live;
  final List<({int invoiceId, String provider, String status, String? ref})>
  items;
  final String? provider;
  final String? lastError;
  final String? tallyUrl;
  final String? tallyCompany;

  bool get connected => status == 'connected';

  factory AccountingState.fromJson(
    Map<String, dynamic> connection,
    Map<String, dynamic> items,
  ) => AccountingState(
    status: connection['status'] as String,
    live: connection['live'] as bool,
    provider: connection['provider'] as String?,
    lastError: connection['last_error'] as String?,
    tallyUrl: connection['tally_url'] as String?,
    tallyCompany: connection['tally_company_name'] as String?,
    items: jsonRows(
      items['items'],
      (row) => (
        invoiceId: row['invoice_id'] as int,
        provider: row['provider'] as String,
        status: row['status'] as String,
        ref: row['external_id'] as String?,
      ),
    ),
  );
}

class EinvoiceConnection {
  const EinvoiceConnection({
    required this.live,
    required this.passwordSet,
    required this.clientSecretSet,
    this.baseUrl,
    this.username,
    this.clientId,
    this.gstNumber,
  });

  final bool live;
  final bool passwordSet;
  final bool clientSecretSet;
  final String? baseUrl;
  final String? username;
  final String? clientId;
  final String? gstNumber;

  factory EinvoiceConnection.fromJson(Map<String, dynamic> json) =>
      EinvoiceConnection(
        live: json['live'] as bool,
        passwordSet: json['password_set'] as bool,
        clientSecretSet: json['client_secret_set'] as bool,
        baseUrl: json['base_url'] as String?,
        username: json['username'] as String?,
        clientId: json['client_id'] as String?,
        gstNumber: json['gst_number'] as String?,
      );
}

class Territory {
  const Territory({
    required this.id,
    required this.name,
    required this.teamId,
    required this.priority,
    required this.isActive,
    required this.rules,
  });

  final int id;
  final String name;
  final int teamId;
  final int priority;
  final bool isActive;
  final List<({int id, String field, String value})> rules;

  factory Territory.fromJson(Map<String, dynamic> json) => Territory(
    id: json['id'] as int,
    name: json['name'] as String,
    teamId: json['team_id'] as int,
    priority: json['priority'] as int,
    isActive: json['is_active'] as bool,
    rules: jsonRows(
      json['rules'],
      (r) => (
        id: r['id'] as int,
        field: r['match_field'] as String,
        value: r['match_value'] as String,
      ),
    ),
  );
}

typedef TeamOption = ({int id, String name});

class SandboxStatus {
  const SandboxStatus({required this.isSandbox, this.parentName, this.sandbox});

  final bool isSandbox;
  final String? parentName;
  final ({String name, String code, String status, String? adminEmail})?
  sandbox;

  factory SandboxStatus.fromJson(Map<String, dynamic> json) {
    final brief = json['sandbox'];
    return SandboxStatus(
      isSandbox: json['is_sandbox'] as bool,
      parentName: json['parent_name'] as String?,
      sandbox: brief == null ? null : _brief(jsonObject(brief)),
    );
  }

  static ({String name, String code, String status, String? adminEmail}) _brief(
    Map<String, dynamic> json,
  ) => (
    name: json['name'] as String,
    code: json['company_code'] as String,
    status: json['status'] as String,
    adminEmail: json['admin_email'] as String?,
  );
}

/// The sandbox sign-in, which the server sends only once.
class SandboxLogin {
  const SandboxLogin({
    required this.email,
    required this.password,
    required this.hint,
    required this.cloned,
  });

  final String email;
  final String password;
  final String hint;
  final Map<String, int> cloned;

  factory SandboxLogin.fromJson(Map<String, dynamic> json) => SandboxLogin(
    email: json['admin_email'] as String,
    password: json['password'] as String,
    hint: json['login_hint'] as String,
    cloned: Map<String, int>.from(json['cloned'] as Map),
  );
}

class ScoringRule {
  const ScoringRule({
    required this.id,
    required this.field,
    required this.operator,
    required this.points,
    required this.isActive,
    this.value,
  });

  final int id;
  final String field;
  final String operator;
  final int points;
  final bool isActive;
  final String? value;

  factory ScoringRule.fromJson(Map<String, dynamic> json) => ScoringRule(
    id: json['id'] as int,
    field: json['field'] as String,
    operator: json['operator'] as String,
    points: json['points'] as int,
    isActive: json['is_active'] as bool,
    value: json['value'] as String?,
  );
}

class ChurnClient {
  const ChurnClient({
    required this.clientId,
    required this.name,
    required this.days,
    required this.band,
  });

  final int clientId;
  final String name;
  final int days;
  final String band;

  factory ChurnClient.fromJson(Map<String, dynamic> json) => ChurnClient(
    clientId: json['client_id'] as int,
    name: json['client_name'] as String,
    days: (json['days_since_last_invoice'] as num).toInt(),
    band: json['band'] as String,
  );
}

typedef ConvertModel = ({bool trained, int samples, num baseRate});

class Predictions {
  const Predictions({required this.churn, this.model});

  final ConvertModel? model;
  final List<ChurnClient> churn;
}

class MarketplaceApp {
  const MarketplaceApp({
    required this.slug,
    required this.name,
    required this.summary,
    required this.settingsHref,
    required this.status,
  });

  final String slug;
  final String name;
  final String summary;
  final String settingsHref;
  final String status;

  factory MarketplaceApp.fromJson(Map<String, dynamic> json) => MarketplaceApp(
    slug: json['slug'] as String,
    name: json['name'] as String,
    summary: json['summary'] as String,
    settingsHref: json['settings_href'] as String,
    status: json['status'] as String,
  );
}

/// A field a company added to leads, deals or clients, or to a custom module.
class FieldDef {
  const FieldDef({
    required this.id,
    required this.name,
    required this.key,
    required this.type,
    required this.isActive,
    this.options,
    this.entityType,
  });

  final int id;
  final String name;
  final String key;
  final String type;
  final bool isActive;
  final List<String>? options;

  /// Null on a custom module field.
  final String? entityType;

  factory FieldDef.fromJson(Map<String, dynamic> json) => FieldDef(
    id: json['id'] as int,
    name: json['name'] as String,
    key: json['field_key'] as String,
    type: json['field_type'] as String,
    isActive: json['is_active'] as bool,
    options: json['options'] == null
        ? null
        : List<String>.from(json['options'] as List),
    entityType: json['entity_type'] as String?,
  );
}

class CustomModule {
  const CustomModule({
    required this.id,
    required this.name,
    required this.slug,
    required this.isActive,
  });

  final int id;
  final String name;
  final String slug;
  final bool isActive;

  factory CustomModule.fromJson(Map<String, dynamic> json) => CustomModule(
    id: json['id'] as int,
    name: json['name'] as String,
    slug: json['slug'] as String,
    isActive: json['is_active'] as bool,
  );
}

class ModuleRecord {
  const ModuleRecord({
    required this.id,
    required this.title,
    required this.values,
  });

  final int id;
  final String title;
  final Map<String, Object?> values;

  factory ModuleRecord.fromJson(Map<String, dynamic> json) => ModuleRecord(
    id: json['id'] as int,
    title: json['title'] as String,
    values: jsonObject(json['values']),
  );
}
