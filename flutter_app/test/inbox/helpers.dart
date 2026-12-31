import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/routes/inbox_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/chat/chat_socket.dart';

import '../ui/fixtures.dart';

Object? fixture(String name) =>
    jsonDecode(File('test/inbox/fixtures/$name.json').readAsStringSync());

Map<String, dynamic> fixtureMap(String name) =>
    fixture(name)! as Map<String, dynamic>;

typedef Reply = (int status, Object? body);

class Request {
  Request(this.method, this.uri, this.headers, this.body);

  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final String body;

  String get path => uri.path;
  Map<String, dynamic> get json => jsonDecode(body) as Map<String, dynamic>;
}

/// Answers by "METHOD /path". Unknown requests are a 404, so a wrong path fails.
class FakeApi implements HttpClientAdapter {
  final routes = <String, FutureOr<Reply> Function(Request request)>{};
  final requests = <Request>[];
  bool offline = false;

  void on(String route, FutureOr<Reply> Function(Request request) handler) =>
      routes[route] = handler;

  void ok(String route, Object? body) => on(route, (_) => (200, body));

  List<Request> to(String route) =>
      requests.where((r) => '${r.method} ${r.path}' == route).toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    final request = Request(
      options.method,
      options.uri,
      Map.of(options.headers),
      utf8.decode(bytes, allowMalformed: true),
    );
    requests.add(request);
    if (offline) throw const SocketException('offline');
    final handler = routes['${request.method} ${request.path}'];
    final (status, body) = handler == null
        ? (404, {'detail': 'Not found'})
        : await handler(request);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class FakeSocket implements ChatSocket {
  final incoming = StreamController<Object?>();
  final sent = <Map<String, dynamic>>[];
  bool closed = false;

  @override
  Stream<Object?> get frames => incoming.stream;

  @override
  void send(String frame) =>
      sent.add(jsonDecode(frame) as Map<String, dynamic>);

  @override
  Future<void> close() async => closed = true;

  void emit(Map<String, Object?> event) => incoming.add(jsonEncode(event));

  /// The server going away.
  Future<void> drop() => incoming.close();
}

/// Hands out a new [FakeSocket] per connection attempt.
class Sockets {
  final opened = <FakeSocket>[];
  final urls = <Uri>[];
  bool refuse = false;

  FakeSocket get last => opened.last;

  Future<ChatSocket> connect(Uri url) async {
    urls.add(url);
    if (refuse) throw const SocketException('refused');
    final socket = FakeSocket();
    opened.add(socket);
    return socket;
  }
}

class SwitchableAuth extends AuthNotifier {
  SwitchableAuth(this.initial);

  final AuthState initial;

  @override
  AuthState build() => initial;

  void set(AuthState next) => state = next;
}

/// Runs microtasks and short timers without waiting for spinners to stop.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The inbox routes at [location], signed in as [role].
Future<ProviderContainer> pumpInbox(
  WidgetTester tester,
  FakeApi api,
  String location, {
  AppRole role = AppRole.sales,
  Sockets? sockets,
  List<dynamic> overrides = const [],
  bool small = false,
  Locale locale = const Locale('en'),
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  if (small) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final router = GoRouter(
    initialLocation: location,
    routes: [
      ...inboxRoutes,
      for (final path in ['/leads/:id', '/clients/:id', '/invoices/:id'])
        GoRoute(
          path: path,
          builder: (_, state) =>
              Scaffold(body: Text('opened ${state.uri.path}')),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        httpAdapterProvider.overrideWithValue(api),
        authProvider.overrideWith(() => SwitchableAuth(signedIn(role))),
        chatSocketConnectorProvider.overrideWithValue(
          (sockets ?? Sockets()).connect,
        ),
        ...overrides.cast(),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        builder: (context, child) => small
            ? MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              )
            : child!,
      ),
    ),
  );
  await settle(tester);
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
}

/// A chat backend that keeps messages, so sends and catch-up behave.
class ChatServer {
  ChatServer(this.api) {
    final status = fixtureMap('chat_status');
    api.ok('GET /api/chat/status', status);
    api.on('GET /api/chat/sync', (_) => (200, sync()));
    api.on('POST /api/chat/ws-ticket', (_) {
      tickets++;
      return (200, {'ticket': 'ticket-$tickets', 'expires_in': 30});
    });
    api.ok('GET /api/chat/presence', {
      'online': [2],
    });
    api.on('GET /api/chat/conversations', (_) {
      return (
        200,
        {
          'items': [conversation()],
          'total': 1,
          'skip': 0,
          'limit': 50,
        },
      );
    });
    api.on('GET /api/chat/conversations/1', (_) => (200, conversation()));
    api.on('GET /api/chat/conversations/1/messages', (request) {
      final query = request.uri.queryParameters;
      final after = int.tryParse(query['after_seq'] ?? '');
      final before = int.tryParse(query['before_seq'] ?? '');
      final limit = int.parse(query['limit']!);
      var rows = messages
          .where(
            (m) =>
                (after == null || (m['seq'] as int) > after) &&
                (before == null || (m['seq'] as int) < before),
          )
          .toList();
      if (rows.length > limit) {
        rows = after != null
            ? rows.sublist(0, limit)
            : rows.sublist(rows.length - limit);
      }
      return (
        200,
        {
          'conversation_id': 1,
          'last_seq': messages.length,
          'items': rows,
          'has_more_before': rows.isNotEmpty && (rows.first['seq'] as int) > 1,
        },
      );
    });
    api.on('POST /api/chat/conversations/1/messages', (request) {
      final id = request.json['client_msg_id'] as String;
      final existing = messages.where((m) => m['client_msg_id'] == id);
      if (existing.isNotEmpty) return (200, existing.first);
      return (201, post(me, request.json['body'] as String, clientMsgId: id));
    });
    api.on('POST /api/chat/conversations/1/read', (request) {
      read = request.json['seq'] as int;
      return (200, {'conversation_id': 1, 'last_read_seq': read});
    });
  }

  static const me = 3;
  static const other = 2;

  final FakeApi api;
  final messages = <Map<String, dynamic>>[];
  int read = 0;
  int otherRead = 0;
  int tickets = 0;

  Map<String, dynamic> post(int sender, String body, {String? clientMsgId}) {
    final seq = messages.length + 1;
    final message = <String, dynamic>{
      'id': seq,
      'conversation_id': 1,
      'seq': seq,
      'sender_id': sender,
      'body': body,
      'unavailable': false,
      'client_msg_id':
          clientMsgId ??
          '00000000-0000-4000-8000-${seq.toString().padLeft(12, '0')}',
      'created_at': DateTime.utc(
        2026,
        12,
        31,
        9,
        seq ~/ 60,
        seq % 60,
      ).toIso8601String(),
      'attachment': null,
      'call': null,
    };
    if (sender == me) read = seq;
    messages.add(message);
    return message;
  }

  Map<String, dynamic> sync() => {
    'conversations': [
      {'id': 1, 'last_seq': messages.length, 'last_read_seq': read},
    ],
    'unread_total': messages.length - read,
  };

  Map<String, dynamic> conversation() => {
    ...fixtureMap('chat_conversation'),
    'last_seq': messages.length,
    'last_read_seq': read,
    'other_last_read_seq': otherRead,
    'unread': messages.length - read,
    'last_message': messages.isEmpty
        ? null
        : {
            'seq': messages.length,
            'sender_id': messages.last['sender_id'],
            'preview': messages.last['body'],
            'attachment': null,
            'call': null,
            'created_at': messages.last['created_at'],
          },
    'last_message_at': messages.isEmpty ? null : messages.last['created_at'],
  };
}
