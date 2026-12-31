import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/chat_socket.dart';

enum ChatAvailability { loading, ready, unavailable, failed }

/// A message of mine that the server has not confirmed yet. Sending it again
/// reuses [clientMsgId], so it is stored once however often it is retried.
class OutgoingMessage {
  OutgoingMessage({
    required this.clientMsgId,
    required this.body,
    required this.createdAt,
    this.file,
  });

  final String clientMsgId;
  final String body;
  final DateTime createdAt;
  final ChatUpload? file;

  /// The server's reason once the send has failed.
  String? error;
  double progress = 0;
  CancelToken? cancel;

  bool get failed => error != null;
}

sealed class ChatEvent {
  const ChatEvent();
}

/// Somebody posted in a conversation; the message itself is fetched over REST.
final class ChatIncoming extends ChatEvent {
  const ChatIncoming(this.conversationId);
  final int conversationId;
}

final class ChatReadReceipt extends ChatEvent {
  const ChatReadReceipt(this.conversationId, this.userId, this.seq);
  final int conversationId;
  final int userId;
  final int seq;
}

final class ChatSynced extends ChatEvent {
  const ChatSynced(this.state);
  final ChatSyncState state;
}

/// A `call.*` frame from the socket.
final class ChatCallFrame extends ChatEvent {
  const ChatCallFrame(this.frame);
  final Map<String, dynamic> frame;
}

/// The socket went away; the server ends a call it was part of.
final class ChatSocketLost extends ChatEvent {
  const ChatSocketLost();
}

/// This connection is about to close for good, e.g. on sign-out. Frames can
/// still be sent while this is delivered.
final class ChatClosing extends ChatEvent {
  const ChatClosing();
}

/// The server confirmed one of my messages.
final class ChatDelivered extends ChatEvent {
  const ChatDelivered(this.conversationId, this.message);
  final int conversationId;
  final ChatMessage message;
}

const _tickSeconds = 5;
const _syncLiveSeconds = 60;
const _syncOfflineSeconds = 15;

/// The signed-in user's chat connection: live socket, catch-up and sending.
///
/// The server is the source of truth. Socket events only say that something
/// changed, and every connect plus a periodic tick reconciles over REST. The
/// socket is closed while the app is in the background and once disposed.
class ChatService extends ChangeNotifier with WidgetsBindingObserver {
  ChatService({
    required ChatRepository repository,
    required this._connect,
    required bool signedIn,
  }) : _repo = repository,
       availability = signedIn
           ? ChatAvailability.loading
           : ChatAvailability.unavailable {
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || !_isBackground(state);
    if (signedIn) _loadStatus();
  }

  final ChatRepository _repo;
  final ChatSocketConnector _connect;

  ChatAvailability availability;
  Object? loadError;
  ChatStatusInfo? info;
  int unreadTotal = 0;
  bool live = false;

  /// The last catch-up request failed, so what is on screen may be old.
  bool syncFailed = false;

  final _events = StreamController<ChatEvent>.broadcast(sync: true);
  final _outbox = <int, List<OutgoingMessage>>{};
  final _sendQueues = <int, Future<void>>{};
  final _typing = <int, ({int userId, Timer timer})>{};
  final _typingSent = <int, Timer>{};

  ChatSocket? _socket;
  StreamSubscription<Object?>? _frames;
  Timer? _tick;
  Timer? _reconnect;
  Timer? _debounce;
  bool _foreground = true;
  bool _inCall = false;
  bool _connecting = false;
  bool _syncing = false;
  bool _syncAgain = false;
  bool _disposed = false;
  int _attempt = 0;
  int _sinceSync = 0;
  int _generation = 0;

  Stream<ChatEvent> get events => _events.stream;
  bool get isDisposed => _disposed;
  bool get foreground => _foreground;
  int get myId => info?.userId ?? 0;

  /// Live updates have dropped or are not offered; the screens say so.
  bool get updatesPaused =>
      availability == ChatAvailability.ready &&
      !live &&
      (_attempt > 0 || info?.wsUrl == null);

  bool get inCall => _inCall;

  /// Runs once when the current call is over.
  VoidCallback? afterCall;

  bool get _active =>
      !_disposed &&
      (_foreground || _inCall) &&
      availability == ChatAvailability.ready;

  /// A call keeps the socket open while the app is in the background: closing
  /// it would end the call.
  set inCall(bool value) {
    if (_disposed || _inCall == value) return;
    _inCall = value;
    if (value) return;
    if (!_foreground) _suspend();
    final next = afterCall;
    afterCall = null;
    // Not from inside the call's own notification.
    if (next != null) scheduleMicrotask(next);
  }

  /// Sends a frame on the chat socket. False when there is no live connection.
  bool sendFrame(Map<String, Object?> frame) {
    final socket = _socket;
    if (_disposed || !live || socket == null) return false;
    socket.send(jsonEncode(frame));
    return true;
  }

  void _suspend() {
    _stopTimers();
    _closeSocket();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> retryLoad() {
    availability = ChatAvailability.loading;
    loadError = null;
    _notify();
    return _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      info = await _repo.status();
    } catch (error) {
      if (_disposed) return;
      final code = error is DioException ? error.response?.statusCode : null;
      // Turned off for this server, or not a company user.
      availability = code == 404 || code == 403
          ? ChatAvailability.unavailable
          : ChatAvailability.failed;
      loadError = error;
      _notify();
      return;
    }
    if (_disposed) return;
    availability = ChatAvailability.ready;
    _notify();
    if (_foreground) _start();
  }

  void _start() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: _tickSeconds), (_) {
      _sinceSync += _tickSeconds;
      if (_sinceSync >= (live ? _syncLiveSeconds : _syncOfflineSeconds)) {
        reconcile();
      }
    });
    reconcile();
    _openSocket();
  }

  Future<void> reconcile() async {
    if (!_active) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    do {
      _syncAgain = false;
      _sinceSync = 0;
      try {
        final state = await _repo.sync();
        if (!_active) break;
        unreadTotal = state.unreadTotal;
        syncFailed = false;
        _notify();
        _events.add(ChatSynced(state));
      } catch (_) {
        if (!_active) break;
        syncFailed = true;
        _notify();
        break;
      }
    } while (_syncAgain);
    _syncing = false;
  }

  void requestReconcile() {
    _debounce?.cancel();
    if (!_active) return;
    _debounce = Timer(const Duration(milliseconds: 400), reconcile);
  }

  Future<void> _openSocket() async {
    final url = info?.wsUrl;
    if (!_active || url == null || _socket != null || _connecting) return;
    final generation = _generation;
    _connecting = true;
    try {
      // Tickets work once and expire in seconds: a new one for every attempt.
      final ticket = await _repo.wsTicket();
      if (generation != _generation) return;
      final socket = await _connect(Uri.parse(url));
      if (generation != _generation) {
        await socket.close();
        return;
      }
      _connecting = false;
      _socket = socket;
      _frames = socket.frames.listen(
        _onFrame,
        onError: (Object _) => _onClosed(socket),
        onDone: () => _onClosed(socket),
      );
      socket.send(jsonEncode({'type': 'auth', 'ticket': ticket}));
    } catch (error) {
      if (generation != _generation) return;
      _connecting = false;
      debugPrint('Chat socket could not open: ${error.runtimeType}');
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _reconnect?.cancel();
    if (!_active) return;
    _reconnect = Timer(reconnectDelay(_attempt++), _openSocket);
    _notify();
  }

  void _onClosed(ChatSocket socket) {
    if (!identical(socket, _socket)) return;
    _closeSocket();
    _events.add(const ChatSocketLost());
    _scheduleReconnect();
  }

  void _closeSocket() {
    _generation++;
    _connecting = false;
    _reconnect?.cancel();
    _frames?.cancel();
    _frames = null;
    _socket?.close().ignore();
    _socket = null;
    live = false;
  }

  void _onFrame(Object? frame) {
    final Object? event;
    try {
      event = jsonDecode(frame as String);
    } on FormatException {
      requestReconcile();
      return;
    }
    if (event is! Map<String, dynamic>) return;
    final conversationId = event['conversation_id'];
    final type = event['type'];
    if (type is String && type.startsWith('call.')) {
      _events.add(ChatCallFrame(event));
      return;
    }
    switch (type) {
      case 'ready':
        _attempt = 0;
        live = true;
        _notify();
        // Anything posted while disconnected is picked up here.
        reconcile();
      case 'typing' when conversationId is int:
        _showTyping(conversationId, event['user_id'] as int);
      case 'message.new' when conversationId is int:
        _clearTyping(conversationId);
        requestReconcile();
        _events.add(ChatIncoming(conversationId));
      case 'conversation.read' when conversationId is int:
        requestReconcile();
        _events.add(
          ChatReadReceipt(
            conversationId,
            event['user_id'] as int,
            event['last_read_seq'] as int,
          ),
        );
    }
  }

  int? typingIn(int conversationId) => _typing[conversationId]?.userId;

  void _showTyping(int conversationId, int userId) {
    _typing[conversationId]?.timer.cancel();
    _typing[conversationId] = (
      userId: userId,
      timer: Timer(
        const Duration(seconds: 4),
        () => _clearTyping(conversationId),
      ),
    );
    _notify();
  }

  void _clearTyping(int conversationId) {
    final shown = _typing.remove(conversationId);
    if (shown == null) return;
    shown.timer.cancel();
    _notify();
  }

  void sendTyping(int conversationId) {
    if (!live || _typingSent.containsKey(conversationId)) return;
    _typingSent[conversationId] = Timer(
      const Duration(seconds: 2),
      () => _typingSent.remove(conversationId),
    );
    _socket?.send(
      jsonEncode({'type': 'typing', 'conversation_id': conversationId}),
    );
  }

  List<OutgoingMessage> outbox(int conversationId) =>
      List.unmodifiable(_outbox[conversationId] ?? const []);

  void send(int conversationId, String body) {
    final message = _queue(conversationId, body, null);
    _enqueue(conversationId, message);
  }

  void sendFile(int conversationId, ChatUpload file, String caption) {
    _deliver(conversationId, _queue(conversationId, caption, file));
  }

  OutgoingMessage _queue(int conversationId, String body, ChatUpload? file) {
    final message = OutgoingMessage(
      clientMsgId: newClientMsgId(),
      body: body,
      createdAt: DateTime.now(),
      file: file,
    );
    (_outbox[conversationId] ??= []).add(message);
    _notify();
    return message;
  }

  /// Text messages of one conversation go one at a time, to keep their order.
  void _enqueue(int conversationId, OutgoingMessage message) {
    final previous = _sendQueues[conversationId] ?? Future<void>.value();
    _sendQueues[conversationId] = previous.then(
      (_) => _deliver(conversationId, message),
    );
  }

  void retry(int conversationId, OutgoingMessage message) {
    if (!message.failed) return;
    message
      ..error = null
      ..progress = 0;
    _notify();
    message.file == null
        ? _enqueue(conversationId, message)
        : _deliver(conversationId, message);
  }

  void discard(int conversationId, OutgoingMessage message) {
    message.cancel?.cancel();
    if (_outbox[conversationId]?.remove(message) ?? false) _notify();
  }

  /// Drops pending copies of messages the server turned out to have.
  void confirm(int conversationId, Iterable<String> clientMsgIds) {
    final waiting = _outbox[conversationId];
    if (waiting == null || waiting.isEmpty) return;
    final ids = clientMsgIds.toSet();
    final before = waiting.length;
    waiting.removeWhere((message) => ids.contains(message.clientMsgId));
    if (waiting.length != before) _notify();
  }

  Future<void> _deliver(int conversationId, OutgoingMessage message) async {
    bool waiting() => _outbox[conversationId]?.contains(message) ?? false;
    if (_disposed || !waiting()) return;
    final file = message.file;
    try {
      final ChatMessage saved;
      if (file == null) {
        saved = await _repo.send(
          conversationId,
          message.body,
          message.clientMsgId,
        );
      } else {
        saved = await _repo.upload(
          conversationId,
          file,
          caption: message.body,
          clientMsgId: message.clientMsgId,
          cancel: message.cancel = CancelToken(),
          onProgress: (fraction) {
            message.progress = fraction;
            _notify();
          },
        );
      }
      if (_disposed) return;
      _outbox[conversationId]?.remove(message);
      _events.add(ChatDelivered(conversationId, saved));
      requestReconcile();
    } catch (error) {
      if (_disposed || !waiting()) return;
      message.error = errorMessage(error);
    }
    _notify();
  }

  static bool _isBackground(AppLifecycleState state) =>
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.paused ||
      state == AppLifecycleState.detached;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed) return;
    if (_isBackground(state)) {
      if (!_foreground) return;
      _foreground = false;
      if (!_inCall) _suspend();
    } else if (state == AppLifecycleState.resumed && !_foreground) {
      _foreground = true;
      _attempt = 0;
      if (availability == ChatAvailability.ready) _start();
      _notify();
    }
  }

  void _stopTimers() {
    _tick?.cancel();
    _debounce?.cancel();
    for (final shown in _typing.values) {
      shown.timer.cancel();
    }
    _typing.clear();
    for (final timer in _typingSent.values) {
      timer.cancel();
    }
    _typingSent.clear();
  }

  @override
  void dispose() {
    if (_disposed) return;
    afterCall = null;
    _events.add(const ChatClosing());
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _stopTimers();
    _closeSocket();
    for (final message in _outbox.values.expand((list) => list)) {
      message.cancel?.cancel();
    }
    _outbox.clear();
    _events.close();
    super.dispose();
  }
}
