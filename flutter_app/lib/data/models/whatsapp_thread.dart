import 'package:perioxia_crm/core/format/format.dart';

class WhatsAppThread {
  final int? leadId;
  final int? clientId;
  final String? name;
  final String? phone;
  final String? lastBody;
  final DateTime? lastAt;
  final bool unanswered;
  final int unread;
  final String? lastMediaType;

  const WhatsAppThread({
    this.leadId,
    this.clientId,
    this.name,
    this.phone,
    this.lastBody,
    this.lastAt,
    required this.unanswered,
    required this.unread,
    this.lastMediaType,
  });

  String get title {
    final label = (name ?? '').trim();
    if (label.isNotEmpty) return label;
    final digits = (phone ?? '').trim();
    if (digits.isNotEmpty) return digits;
    return 'Conversation';
  }

  factory WhatsAppThread.fromJson(Map<String, dynamic> json) => WhatsAppThread(
    leadId: json['lead_id'] as int?,
    clientId: json['client_id'] as int?,
    name: json['name'] as String?,
    phone: json['phone'] as String?,
    lastBody: json['last_body'] as String?,
    lastAt: parseApiDate(json['last_at']),
    unanswered: json['unanswered'] as bool,
    unread: json['unread'] as int,
    lastMediaType: json['last_media_type'] as String?,
  );
}

class WhatsAppChatMessage {
  final int id;
  final int? templateId;
  final String direction;
  final String? body;
  final String status;
  final String? error;
  final DateTime? createdAt;
  final String? mediaUrl;
  final String? mediaName;
  final DateTime? readAt;

  const WhatsAppChatMessage({
    required this.id,
    this.templateId,
    required this.direction,
    this.body,
    required this.status,
    this.error,
    this.createdAt,
    this.mediaUrl,
    this.mediaName,
    this.readAt,
  });

  bool get isInbound => direction.toLowerCase() == 'inbound';
  bool get failed => status == 'failed';

  factory WhatsAppChatMessage.fromJson(Map<String, dynamic> json) =>
      WhatsAppChatMessage(
        id: json['id'] as int,
        templateId: json['template_id'] as int?,
        direction: json['direction'] as String,
        body: json['body'] as String?,
        status: json['status'] as String,
        error: json['error'] as String?,
        createdAt: parseApiDate(json['created_at']),
        mediaUrl: json['media_url'] as String?,
        mediaName: json['media_name'] as String?,
        readAt: parseApiDate(json['read_at']),
      );
}

class WhatsAppThreadMessages {
  const WhatsAppThreadMessages({
    required this.items,
    required this.sessionOpen,
    this.sessionExpiresAt,
  });

  factory WhatsAppThreadMessages.fromJson(Map<String, dynamic> json) =>
      WhatsAppThreadMessages(
        items: [
          for (final item in json['items'] as List)
            WhatsAppChatMessage.fromJson(item as Map<String, dynamic>),
        ],
        sessionOpen: json['session_open'] as bool,
        sessionExpiresAt: parseApiDate(json['session_expires_at']),
      );

  /// Newest first, at most 100.
  final List<WhatsAppChatMessage> items;
  final bool sessionOpen;
  final DateTime? sessionExpiresAt;
}

class WhatsAppTemplate {
  const WhatsAppTemplate({required this.id, required this.name, this.body});

  factory WhatsAppTemplate.fromJson(Map<String, dynamic> json) =>
      WhatsAppTemplate(
        id: json['id'] as int,
        name: json['name'] as String,
        body: json['body'] as String?,
      );

  final int id;
  final String name;
  final String? body;
}
