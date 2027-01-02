/// Shapes of the campaign, mass email, template, mailbox, calendar, lead sheet
/// and WhatsApp setup endpoints.
library;

import 'package:perioxia_crm/data/models/sales_json.dart';

class CampaignRecipient {
  const CampaignRecipient({required this.email, required this.status});

  factory CampaignRecipient.fromJson(Map<String, dynamic> json) =>
      CampaignRecipient(
        email: json['to_email'] as String?,
        status: json['status'] as String,
      );

  final String? email;
  final String status;
}

class Campaign {
  const Campaign({
    required this.id,
    required this.name,
    required this.subject,
    required this.body,
    required this.audience,
    required this.status,
    this.recipients = const [],
  });

  factory Campaign.fromJson(Map<String, dynamic> json) => Campaign(
    id: json['id'] as int,
    name: json['name'] as String,
    subject: json['subject'] as String,
    body: json['body'] as String,
    audience: json['audience'] as String,
    status: json['status'] as String,
  );

  /// The one-campaign response, which also lists the recipients.
  factory Campaign.detail(Map<String, dynamic> json) {
    final row = Campaign.fromJson(json);
    return Campaign(
      id: row.id,
      name: row.name,
      subject: row.subject,
      body: row.body,
      audience: row.audience,
      status: row.status,
      recipients: jsonRows(json['recipients'], CampaignRecipient.fromJson),
    );
  }

  final int id;
  final String name;
  final String subject;
  final String body;
  final String audience;
  final String status;
  final List<CampaignRecipient> recipients;

  bool get isDraft => status == 'draft';
}

typedef SendTotals = ({int sent, int skipped, int failed});

SendTotals sendTotals(Map<String, dynamic> json) => (
  sent: json['sent'] as int,
  skipped: json['skipped'] as int,
  failed: json['failed'] as int,
);

class Blast {
  const Blast({
    required this.subject,
    required this.audience,
    required this.totals,
  });

  factory Blast.fromJson(Map<String, dynamic> json) => Blast(
    subject: json['subject'] as String,
    audience: json['audience'] as String,
    totals: (
      sent: json['sent_count'] as int,
      skipped: json['skipped_count'] as int,
      failed: json['failed_count'] as int,
    ),
  );

  final String subject;
  final String audience;
  final SendTotals totals;
}

typedef MassEmail = ({int remainingToday, List<Blast> blasts});

class EmailTemplate {
  const EmailTemplate({
    required this.id,
    required this.name,
    required this.subject,
    required this.body,
  });

  factory EmailTemplate.fromJson(Map<String, dynamic> json) => EmailTemplate(
    id: json['id'] as int,
    name: json['name'] as String,
    subject: json['subject'] as String,
    body: json['body'] as String,
  );

  final int id;
  final String name;
  final String subject;
  final String body;
}

/// A person's connected mailbox or calendar.
class Connection {
  const Connection({
    required this.connected,
    required this.provider,
    required this.email,
    required this.status,
    required this.google,
    required this.microsoft,
    this.lastSyncedAt,
  });

  factory Connection.fromJson(Map<String, dynamic> json) {
    final providers = jsonObject(json['providers']);
    return Connection(
      connected: json['connected'] as bool,
      provider: json['provider'] as String?,
      email: json['email'] as String?,
      status: json['status'] as String?,
      google: providers['google'] as bool,
      microsoft: providers['microsoft'] as bool,
      lastSyncedAt: json['last_synced_at'] as String?,
    );
  }

  final bool connected;
  final String? provider;
  final String? email;
  final String? status;

  /// Which providers this server can connect.
  final bool google;
  final bool microsoft;

  /// Mailbox only.
  final String? lastSyncedAt;
}

class Booking {
  const Booking({
    required this.slug,
    required this.hostUserId,
    required this.hostName,
    required this.publicPath,
    required this.isLive,
  });

  factory Booking.fromJson(Map<String, dynamic> json) => Booking(
    slug: json['slug'] as String?,
    hostUserId: json['host_user_id'] as int?,
    hostName: json['host_name'] as String?,
    publicPath: json['public_path'] as String?,
    isLive: json['is_live'] as bool,
  );

  final String? slug;
  final int? hostUserId;
  final String? hostName;
  final String? publicPath;
  final bool isLive;
}

class LeadSheet {
  const LeadSheet({
    required this.url,
    required this.lastResult,
    required this.lastSyncedAt,
  });

  factory LeadSheet.fromJson(Map<String, dynamic> json) => LeadSheet(
    url: json['url'] as String?,
    lastResult: json['last_result'] as String?,
    lastSyncedAt: json['last_synced_at'] as String?,
  );

  final String? url;
  final String? lastResult;
  final String? lastSyncedAt;
}

class WhatsAppConnection {
  const WhatsAppConnection({
    required this.configured,
    required this.source,
    required this.cadenceTemplateId,
    required this.webhookPath,
  });

  factory WhatsAppConnection.fromJson(Map<String, dynamic> json) =>
      WhatsAppConnection(
        configured: json['configured'] as bool,
        source: json['source'] as String?,
        cadenceTemplateId: json['cadence_template_id'] as int?,
        webhookPath: json['webhook_path'] as String,
      );

  final bool configured;
  final String? source;
  final int? cadenceTemplateId;
  final String webhookPath;
}

class WhatsAppProviderTemplate {
  const WhatsAppProviderTemplate({
    required this.id,
    required this.name,
    required this.providerTemplateId,
  });

  factory WhatsAppProviderTemplate.fromJson(Map<String, dynamic> json) =>
      WhatsAppProviderTemplate(
        id: json['id'] as int,
        name: json['name'] as String,
        providerTemplateId: json['provider_template_id'] as String,
      );

  final int id;
  final String name;
  final String providerTemplateId;
}
