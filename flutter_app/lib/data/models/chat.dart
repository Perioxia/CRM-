import 'package:perioxia_crm/core/format/format.dart';

// Every key the server always sends is cast without a fallback, so a changed
// response shows as an error instead of an empty screen.

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) parse) => [
  for (final item in raw as List) parse(item as Map<String, dynamic>),
];

class ChatPerson {
  const ChatPerson({
    required this.id,
    required this.fullName,
    this.role,
    this.team,
    required this.isActive,
  });

  factory ChatPerson.fromJson(Map<String, dynamic> json) => ChatPerson(
    id: json['id'] as int,
    fullName: json['full_name'] as String,
    role: json['role'] as String?,
    team: json['team'] as String?,
    isActive: json['is_active'] as bool,
  );

  final int id;
  final String fullName;
  final String? role;
  final String? team;
  final bool isActive;
}

class ChatCall {
  const ChatCall({
    required this.status,
    this.durationS,
    required this.callerId,
  });

  factory ChatCall.fromJson(Map<String, dynamic> json) => ChatCall(
    status: json['status'] as String,
    durationS: json['duration_s'] as int?,
    callerId: json['caller_id'] as int,
  );

  final String status;
  final int? durationS;
  final int callerId;
}

class ChatLastMessage {
  const ChatLastMessage({
    required this.senderId,
    this.preview,
    this.attachment,
    this.call,
  });

  factory ChatLastMessage.fromJson(Map<String, dynamic> json) =>
      ChatLastMessage(
        senderId: json['sender_id'] as int,
        preview: json['preview'] as String?,
        attachment: json['attachment'] as String?,
        call: json['call'] == null
            ? null
            : ChatCall.fromJson(json['call'] as Map<String, dynamic>),
      );

  final int senderId;

  /// Null when the message cannot be decrypted.
  final String? preview;

  /// The attachment category, if the message carries a file.
  final String? attachment;
  final ChatCall? call;
}

class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.isTeam,
    this.teamName,
    required this.memberCount,
    required this.members,
    this.otherUser,
    required this.lastReadSeq,
    required this.otherLastReadSeq,
    required this.unread,
    this.lastMessage,
    this.lastMessageAt,
  });

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final isTeam = json['kind'] as String == 'team';
    final team = isTeam ? json['team'] as Map<String, dynamic> : null;
    return ChatConversation(
      id: json['id'] as int,
      isTeam: isTeam,
      teamName: team?['name'] as String?,
      memberCount: team == null ? 0 : team['member_count'] as int,
      // Team members carry only id, name and whether they are active.
      members: _list(json['members'], ChatPerson.fromJson),
      otherUser: json['other_user'] == null
          ? null
          : ChatPerson.fromJson(json['other_user'] as Map<String, dynamic>),
      lastReadSeq: json['last_read_seq'] as int,
      otherLastReadSeq: json['other_last_read_seq'] as int,
      unread: json['unread'] as int,
      lastMessage: json['last_message'] == null
          ? null
          : ChatLastMessage.fromJson(
              json['last_message'] as Map<String, dynamic>,
            ),
      lastMessageAt: parseApiDate(json['last_message_at']),
    );
  }

  final int id;
  final bool isTeam;
  final String? teamName;
  final int memberCount;
  final List<ChatPerson> members;
  final ChatPerson? otherUser;
  final int lastReadSeq;
  final int otherLastReadSeq;
  final int unread;
  final ChatLastMessage? lastMessage;
  final DateTime? lastMessageAt;

  String get title => (isTeam ? teamName : otherUser?.fullName) ?? '—';

  /// A direct chat with a deactivated person is read only.
  bool get canSend => isTeam || (otherUser?.isActive ?? false);

  String? memberName(int userId) {
    for (final member in members) {
      if (member.id == userId) return member.fullName;
    }
    return null;
  }
}

class ChatConversationPage {
  const ChatConversationPage({required this.items, required this.total});

  factory ChatConversationPage.fromJson(Map<String, dynamic> json) =>
      ChatConversationPage(
        items: _list(json['items'], ChatConversation.fromJson),
        total: json['total'] as int,
      );

  final List<ChatConversation> items;
  final int total;
}

class ChatAttachment {
  const ChatAttachment({
    this.id,
    required this.category,
    required this.size,
    this.filename,
    this.url,
    this.urlExpiresAt,
  });

  factory ChatAttachment.fromJson(Map<String, dynamic> json) => ChatAttachment(
    id: json['id'] as int,
    category: json['category'] as String,
    size: json['size'] as int,
    filename: json['filename'] as String?,
    url: json['url'] as String,
    urlExpiresAt: json['url_expires_at'] as int,
  );

  final int? id;
  final String category;
  final int size;
  final String? filename;

  /// Short-lived signed download link. Null while the file is uploading.
  final String? url;

  /// Epoch seconds.
  final int? urlExpiresAt;

  ChatAttachment withLink(String url, int expiresAt) => ChatAttachment(
    id: id,
    category: category,
    size: size,
    filename: filename,
    url: url,
    urlExpiresAt: expiresAt,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.seq,
    required this.senderId,
    this.body,
    required this.unavailable,
    required this.clientMsgId,
    required this.createdAt,
    this.attachment,
    this.call,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    seq: json['seq'] as int,
    senderId: json['sender_id'] as int,
    body: json['body'] as String?,
    unavailable: json['unavailable'] as bool,
    clientMsgId: json['client_msg_id'] as String,
    createdAt: parseApiDate(json['created_at'])!,
    attachment: json['attachment'] == null
        ? null
        : ChatAttachment.fromJson(json['attachment'] as Map<String, dynamic>),
    call: json['call'] == null
        ? null
        : ChatCall.fromJson(json['call'] as Map<String, dynamic>),
  );

  final int seq;
  final int senderId;
  final String? body;
  final bool unavailable;
  final String clientMsgId;
  final DateTime createdAt;
  final ChatAttachment? attachment;
  final ChatCall? call;

  ChatMessage withAttachment(ChatAttachment attachment) => ChatMessage(
    seq: seq,
    senderId: senderId,
    body: body,
    unavailable: unavailable,
    clientMsgId: clientMsgId,
    createdAt: createdAt,
    attachment: attachment,
    call: call,
  );
}

class ChatMessagePage {
  const ChatMessagePage({required this.items, required this.hasMoreBefore});

  factory ChatMessagePage.fromJson(Map<String, dynamic> json) =>
      ChatMessagePage(
        items: _list(json['items'], ChatMessage.fromJson),
        hasMoreBefore: json['has_more_before'] as bool,
      );

  final List<ChatMessage> items;
  final bool hasMoreBefore;
}

class ChatFileLimits {
  const ChatFileLimits({
    required this.maxDocBytes,
    required this.maxMediaBytes,
    required this.maxCaptionChars,
    required this.accept,
  });

  final int maxDocBytes;
  final int maxMediaBytes;
  final int maxCaptionChars;

  /// Allowed extensions, each with its dot.
  final Set<String> accept;
}

class ChatStatusInfo {
  const ChatStatusInfo({
    required this.userId,
    this.wsUrl,
    required this.maxBodyChars,
    this.files,
    required this.callsEnabled,
    required this.ringSeconds,
  });

  factory ChatStatusInfo.fromJson(Map<String, dynamic> json) {
    final files = json['files'] as Map<String, dynamic>;
    final calls = json['calls'] as Map<String, dynamic>;
    return ChatStatusInfo(
      userId: json['user_id'] as int,
      wsUrl: json['ws_url'] as String?,
      maxBodyChars: json['max_body_chars'] as int,
      // Calls are set up over the socket, so there are none without one.
      callsEnabled: calls['enabled'] as bool && json['ws_url'] != null,
      ringSeconds: calls['ring_seconds'] as int,
      files: files['enabled'] as bool
          ? ChatFileLimits(
              maxDocBytes: files['max_doc_bytes'] as int,
              maxMediaBytes: files['max_media_bytes'] as int,
              maxCaptionChars: files['max_caption_chars'] as int,
              accept: Set<String>.from(files['accept'] as List),
            )
          : null,
    );
  }

  final int userId;

  /// Null when the server offers no live updates.
  final String? wsUrl;
  final int maxBodyChars;

  /// Null when file sharing is off.
  final ChatFileLimits? files;

  final bool callsEnabled;

  /// How long the server lets a call ring.
  final int ringSeconds;
}

class ChatSyncState {
  const ChatSyncState({required this.unreadTotal, required this.lastSeqs});

  factory ChatSyncState.fromJson(Map<String, dynamic> json) => ChatSyncState(
    unreadTotal: json['unread_total'] as int,
    lastSeqs: {
      for (final row in json['conversations'] as List)
        (row as Map<String, dynamic>)['id'] as int: row['last_seq'] as int,
    },
  );

  final int unreadTotal;

  /// Conversation id to its newest message number.
  final Map<int, int> lastSeqs;
}
