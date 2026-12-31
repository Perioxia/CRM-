import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';

abstract class ChatSocket {
  Stream<Object?> get frames;
  void send(String frame);
  Future<void> close();
}

typedef ChatSocketConnector = Future<ChatSocket> Function(Uri url);

/// The server only accepts listed origins. A phone app has none of its own, so
/// it sends the origin of the site it signs in to.
String get chatSocketOrigin => Uri.parse(AppConstants.apiBaseUrl).origin;

final chatSocketConnectorProvider = Provider<ChatSocketConnector>(
  (ref) => _IoChatSocket.connect,
);

class _IoChatSocket implements ChatSocket {
  _IoChatSocket(this._socket);

  static Future<ChatSocket> connect(Uri url) async {
    final pending = WebSocket.connect(
      url.toString(),
      headers: {'Origin': chatSocketOrigin},
    );
    final socket = await pending.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        pending.then((late) => late.close()).ignore();
        throw const SocketException('Chat socket timed out');
      },
    );
    // Finds a connection that died without closing, e.g. after a network change.
    socket.pingInterval = const Duration(seconds: 20);
    return _IoChatSocket(socket);
  }

  final WebSocket _socket;

  @override
  Stream<Object?> get frames => _socket;

  @override
  void send(String frame) => _socket.add(frame);

  @override
  Future<void> close() => _socket.close();
}
