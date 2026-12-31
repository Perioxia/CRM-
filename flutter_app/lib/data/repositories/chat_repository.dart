import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/chat.dart';

const _chat = '/api/chat';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(
    ref.watch(apiClientProvider),
    // Uploads carry their own short-lived token, never the sign-in.
    buildDio(ref.watch(httpAdapterProvider)),
  ),
);

/// Upload and download links may be relative to the API host.
Uri chatFileUri(String url) => Uri.parse(AppConstants.apiBaseUrl).resolve(url);

/// UTF-8 text as unpadded base64url, for the upload headers.
String encodeChatHeader(String text) =>
    base64Url.encode(utf8.encode(text)).replaceAll('=', '');

class ChatUpload {
  const ChatUpload({
    required this.name,
    required this.size,
    required this.open,
  });

  final String name;
  final int size;

  /// A new stream on every call, so a failed upload can be sent again.
  final Stream<List<int>> Function() open;
}

typedef _Grant = ({String token, String base, DateTime expiresAt});

class ChatRepository {
  ChatRepository(this._api, this._uploads);

  final ApiClient _api;
  final Dio _uploads;
  _Grant? _grant;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get<dynamic>(
      '$_chat$path',
      queryParameters: query,
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> _post(String path, [Object? data]) async {
    final response = await _api.post<dynamic>('$_chat$path', data: data);
    return response.data as Map<String, dynamic>;
  }

  Future<ChatStatusInfo> status() async =>
      ChatStatusInfo.fromJson(await _get('/status'));

  Future<ChatSyncState> sync() async =>
      ChatSyncState.fromJson(await _get('/sync'));

  /// [skip] counts direct chats only; team rooms all come with the first page.
  Future<ChatConversationPage> conversations({
    int skip = 0,
    int limit = 50,
  }) async => ChatConversationPage.fromJson(
    await _get('/conversations', {'skip': skip, 'limit': limit}),
  );

  Future<ChatConversation> conversation(int id) async =>
      ChatConversation.fromJson(await _get('/conversations/$id'));

  Future<List<ChatPerson>> directory(String query, {int limit = 50}) async {
    final data = await _get('/directory', {
      if (query.isNotEmpty) 'q': query,
      'limit': limit,
    });
    return [
      for (final item in data['items'] as List)
        ChatPerson.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<ChatConversation> startDirect(int userId) async =>
      ChatConversation.fromJson(
        await _post('/conversations/direct', {'user_id': userId}),
      );

  Future<Set<int>> presence(Iterable<int> userIds) async {
    final data = await _get('/presence', {'user_ids': userIds.join(',')});
    return Set<int>.from(data['online'] as List);
  }

  Future<ChatMessagePage> messages(
    int conversationId, {
    int? beforeSeq,
    int? afterSeq,
    int limit = 50,
  }) async => ChatMessagePage.fromJson(
    await _get('/conversations/$conversationId/messages', {
      'before_seq': ?beforeSeq,
      'after_seq': ?afterSeq,
      'limit': limit,
    }),
  );

  Future<ChatMessage> send(
    int conversationId,
    String body,
    String clientMsgId,
  ) async => ChatMessage.fromJson(
    await _post('/conversations/$conversationId/messages', {
      'body': body,
      'client_msg_id': clientMsgId,
    }),
  );

  Future<void> markRead(int conversationId, int seq) async {
    await _post('/conversations/$conversationId/read', {'seq': seq});
  }

  /// STUN and TURN servers for a call, in the shape WebRTC takes them.
  Future<List<Map<String, dynamic>>> iceServers() async => [
    for (final server
        in (await _get('/calls/ice-servers'))['ice_servers'] as List)
      Map<String, dynamic>.from(server as Map),
  ];

  /// Single use and short lived: ask for one per connection.
  Future<String> wsTicket() async =>
      (await _post('/ws-ticket'))['ticket'] as String;

  Future<Map<int, ({String url, int expiresAt})>> attachmentLinks(
    List<int> ids,
  ) async {
    final data = await _post('/attachments/links', {'ids': ids});
    return {
      for (final entry in (data['links'] as Map<String, dynamic>).entries)
        int.parse(entry.key): (
          url: (entry.value as Map)['url'] as String,
          expiresAt: (entry.value as Map)['url_expires_at'] as int,
        ),
    };
  }

  Future<_Grant> _uploadGrant({bool fresh = false}) async {
    final held = _grant;
    if (!fresh &&
        held != null &&
        held.expiresAt.difference(DateTime.now()).inSeconds > 60) {
      return held;
    }
    final data = await _post('/upload-token');
    return _grant = (
      token: data['token'] as String,
      base: data['upload_base'] as String,
      expiresAt: DateTime.now().add(
        Duration(seconds: data['expires_in'] as int),
      ),
    );
  }

  Future<ChatMessage> upload(
    int conversationId,
    ChatUpload file, {
    required String caption,
    required String clientMsgId,
    CancelToken? cancel,
    void Function(double fraction)? onProgress,
  }) async {
    Future<ChatMessage> post(_Grant grant) async {
      final response = await _uploads.postUri<dynamic>(
        chatFileUri('${grant.base}/conversations/$conversationId/files'),
        data: file.open(),
        cancelToken: cancel,
        onSendProgress: (sent, _) => onProgress?.call(sent / file.size),
        options: Options(
          contentType: 'application/octet-stream',
          receiveTimeout: const Duration(seconds: 90),
          headers: {
            Headers.contentLengthHeader: file.size,
            'X-Chat-Upload-Token': grant.token,
            'X-File-Name': encodeChatHeader(file.name),
            'X-Client-Msg-Id': clientMsgId,
            if (caption.isNotEmpty) 'X-Caption': encodeChatHeader(caption),
          },
        ),
      );
      return ChatMessage.fromJson(response.data as Map<String, dynamic>);
    }

    try {
      return await post(await _uploadGrant());
    } on DioException catch (e) {
      // A token from an earlier sign-in looks like 404: try once with a new one.
      if (e.response?.statusCode != 404) rethrow;
      return post(await _uploadGrant(fresh: true));
    }
  }
}
