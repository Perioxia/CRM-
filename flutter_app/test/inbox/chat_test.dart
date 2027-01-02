import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_composer.dart';

import 'helpers.dart';

/// The socket is open and the server has said it is ready.
Future<FakeSocket> ready(WidgetTester tester, Sockets sockets) async {
  sockets.last.emit({'type': 'ready', 'user_id': ChatServer.me});
  await settle(tester);
  return sockets.last;
}

Future<void> type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).last, text);
  await tester.pump();
  await tester.tap(find.byTooltip('Send'));
  await settle(tester);
}

void background(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void foreground(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  late FakeApi api;
  late ChatServer server;
  late Sockets sockets;

  setUp(() {
    api = FakeApi();
    server = ChatServer(api);
    sockets = Sockets();
  });

  group('connection', () {
    testWidgets('authenticates with a new ticket for every connection', (
      tester,
    ) async {
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      expect(sockets.opened, hasLength(1));
      expect(sockets.last.sent.single, {'type': 'auth', 'ticket': 'ticket-1'});
      expect(sockets.urls.single.toString(), 'ws://127.0.0.1:8010/api/chat/ws');
      await ready(tester, sockets);

      await sockets.last.drop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(sockets.opened, hasLength(2));
      expect(sockets.last.sent.single, {'type': 'auth', 'ticket': 'ticket-2'});
    });

    testWidgets('backs off 1, 2 then 4 seconds while it cannot connect', (
      tester,
    ) async {
      sockets.refuse = true;
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      expect(sockets.urls, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(sockets.urls, hasLength(2));
      await tester.pump(const Duration(seconds: 1));
      expect(sockets.urls, hasLength(2));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      expect(sockets.urls, hasLength(3));
      await tester.pump(const Duration(seconds: 3));
      expect(sockets.urls, hasLength(3));
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pump();
      expect(sockets.urls, hasLength(4));
      expect(
        find.text('Live updates paused — messages refresh every few seconds.'),
        findsOneWidget,
      );
    });

    test('backoff is capped at 30 seconds', () {
      expect(
        [for (var i = 0; i < 8; i++) reconnectDelay(i).inSeconds],
        [1, 2, 4, 8, 16, 30, 30, 30],
      );
    });

    testWidgets('closes in the background and catches up on return', (
      tester,
    ) async {
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      final first = await ready(tester, sockets);

      background(tester);
      await settle(tester);
      expect(first.closed, isTrue);
      server.post(ChatServer.other, 'while you were away');
      api.requests.clear();
      await tester.pump(const Duration(minutes: 2));
      expect(sockets.opened, hasLength(1));
      expect(api.requests, isEmpty, reason: 'nothing runs in the background');

      foreground(tester);
      await settle(tester);
      expect(sockets.opened, hasLength(2));
      await ready(tester, sockets);
      expect(find.text('while you were away'), findsOneWidget);
    });

    testWidgets('closes on sign-out even with no chat screen open', (
      tester,
    ) async {
      final container = await pumpInbox(
        tester,
        api,
        '/chat/1',
        sockets: sockets,
      );
      await ready(tester, sockets);
      final service = container.read(chatServiceProvider);
      // Leave chat, so that nothing listens to the chat providers.
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/leads/1');
      await settle(tester);
      expect(find.text('opened /leads/1'), findsOneWidget);
      expect(sockets.last.closed, isFalse);

      (container.read(authProvider.notifier) as SwitchableAuth).set(
        const AuthState(status: AuthStatus.unauthenticated),
      );
      expect(sockets.last.closed, isTrue);
      expect(service.isDisposed, isTrue);
      await tester.pump(const Duration(minutes: 1));
      expect(sockets.opened, hasLength(1));
    });

    testWidgets('closes on sign-out with a chat screen covered by another', (
      tester,
    ) async {
      final container = await pumpInbox(
        tester,
        api,
        '/chat/1',
        sockets: sockets,
      );
      await ready(tester, sockets);
      GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/leads/1');
      await settle(tester);
      expect(find.text('opened /leads/1'), findsOneWidget);

      (container.read(authProvider.notifier) as SwitchableAuth).set(
        const AuthState(status: AuthStatus.unauthenticated),
      );
      expect(sockets.last.closed, isTrue);
    });

    testWidgets('a team change replaces the connection', (tester) async {
      final container = await pumpInbox(
        tester,
        api,
        '/chat/1',
        sockets: sockets,
      );
      final first = await ready(tester, sockets);
      container.read(dataScopeProvider.notifier).reset();
      await settle(tester);
      expect(first.closed, isTrue);
      expect(sockets.opened, hasLength(2));
      expect(sockets.last.sent.single['ticket'], 'ticket-2');
    });

    testWidgets('counts unread for a badge', (tester) async {
      server.post(ChatServer.other, 'one');
      final container = await pumpInbox(tester, api, '/chat', sockets: sockets);
      container.listen(chatUnreadProvider, (_, _) {});
      expect(container.read(chatUnreadProvider), 1);
      final socket = await ready(tester, sockets);
      server.post(ChatServer.other, 'two');
      socket.emit({
        'type': 'message.new',
        'conversation_id': 1,
        'seq': 2,
        'sender_id': ChatServer.other,
      });
      await settle(tester);
      expect(container.read(chatUnreadProvider), 2);
      expect(find.text('two'), findsOneWidget);
    });
  });

  group('messages', () {
    testWidgets('a socket event and REST never show a message twice', (
      tester,
    ) async {
      server.post(ChatServer.other, 'hello');
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      final socket = await ready(tester, sockets);
      expect(find.text('hello'), findsOneWidget);
      expect(server.read, 1, reason: 'the open thread was marked read');

      await type(tester, 'mine');
      for (var i = 0; i < 2; i++) {
        socket.emit({
          'type': 'message.new',
          'conversation_id': 1,
          'seq': 2,
          'sender_id': ChatServer.me,
        });
      }
      await settle(tester);
      expect(find.text('mine'), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('Sending…'), findsNothing);
    });

    testWidgets('resending keeps the client id, so nothing is posted twice', (
      tester,
    ) async {
      sockets.refuse = true;
      var lose = true;
      final send = api.routes['POST /api/chat/conversations/1/messages']!;
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      api.on('POST /api/chat/conversations/1/messages', (request) async {
        final reply = await send(request);
        // Stored, but the answer does not arrive.
        return lose ? (502, {'detail': 'Bad gateway'}) : reply;
      });

      await type(tester, 'only once');
      expect(find.textContaining('Not sent'), findsOneWidget);
      lose = false;
      await tester.tap(find.text('Retry').last);
      await settle(tester);

      final posts = api.to('POST /api/chat/conversations/1/messages');
      expect(posts, hasLength(2));
      expect(
        posts.last.json['client_msg_id'],
        posts.first.json['client_msg_id'],
      );
      expect(posts.first.json['body'], 'only once');
      expect(server.messages, hasLength(1));
      expect(find.text('only once'), findsOneWidget);
      expect(find.textContaining('Not sent'), findsNothing);
    });

    testWidgets('a failed message survives leaving the thread', (tester) async {
      final container = await pumpInbox(
        tester,
        api,
        '/chat/1',
        sockets: sockets,
      );
      api.on(
        'POST /api/chat/conversations/1/messages',
        (_) => (409, {'detail': 'This user is deactivated'}),
      );
      await type(tester, 'kept');
      expect(find.text('Not sent · This user is deactivated'), findsOneWidget);
      expect(container.read(chatServiceProvider).outbox(1).single.body, 'kept');
    });

    testWidgets('quick sends go one at a time, in order', (tester) async {
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      for (final text in ['first', 'second', 'third']) {
        await tester.enterText(find.byType(TextField).last, text);
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
      }
      await settle(tester);
      expect(server.messages.map((m) => m['body']), [
        'first',
        'second',
        'third',
      ]);
    });

    testWidgets('fetches what was skipped when my send jumps ahead', (
      tester,
    ) async {
      server.post(ChatServer.other, 'one');
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      await ready(tester, sockets);
      // Posted by the other side, but its event never arrives.
      server.post(ChatServer.other, 'missed');
      await type(tester, 'reply');
      expect(find.text('missed'), findsOneWidget);
      expect(find.text('reply'), findsOneWidget);
    });

    testWidgets('loads older messages a page at a time', (tester) async {
      for (var i = 1; i <= 70; i++) {
        server.post(ChatServer.other, 'message $i');
      }
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      expect(find.text('message 70'), findsOneWidget);
      for (
        var i = 0;
        i < 40 && find.text('message 1').evaluate().isEmpty;
        i++
      ) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
        await settle(tester);
      }
      expect(find.text('message 1'), findsOneWidget);
      final older = api
          .to('GET /api/chat/conversations/1/messages')
          .where((r) => r.uri.queryParameters.containsKey('before_seq'));
      expect(older.single.uri.queryParameters['before_seq'], '21');
    });

    testWidgets('shows Seen once the other person has read', (tester) async {
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      final socket = await ready(tester, sockets);
      await type(tester, 'did you see');
      expect(find.text('Seen'), findsNothing);
      server.otherRead = 1;
      socket.emit({
        'type': 'conversation.read',
        'conversation_id': 1,
        'user_id': ChatServer.other,
        'last_read_seq': 1,
      });
      await settle(tester);
      expect(find.text('Seen'), findsOneWidget);
    });

    testWidgets('shows typing and sends it at most every two seconds', (
      tester,
    ) async {
      await pumpInbox(tester, api, '/chat/1', sockets: sockets);
      final socket = await ready(tester, sockets);
      socket.emit({
        'type': 'typing',
        'conversation_id': 1,
        'user_id': ChatServer.other,
      });
      await settle(tester);
      expect(find.text('typing…'), findsWidgets);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('typing…'), findsNothing);

      await tester.enterText(find.byType(TextField).last, 'a');
      await tester.enterText(find.byType(TextField).last, 'ab');
      await tester.pump();
      expect(socket.sent.where((f) => f['type'] == 'typing').single, {
        'type': 'typing',
        'conversation_id': 1,
      });
    });

    testWidgets('uploads a picked file with the token and headers', (
      tester,
    ) async {
      api.ok('POST /api/chat/upload-token', {
        'token': 'upload-token',
        'upload_base': 'http://127.0.0.1:8010/api/chat',
        'expires_in': 600,
      });
      api.on('POST /api/chat/conversations/1/files', (request) {
        final message = server.post(
          ChatServer.me,
          'see this',
          clientMsgId: request.headers['X-Client-Msg-Id'] as String,
        );
        return (201, message);
      });
      final file = ChatUpload(
        name: 'quote.pdf',
        size: 5,
        open: () => Stream.value('%PDF-'.codeUnits),
      );
      await pumpInbox(
        tester,
        api,
        '/chat/1',
        sockets: sockets,
        overrides: [chatFilePickerProvider.overrideWithValue(() async => file)],
      );
      await tester.tap(find.byTooltip('Attach a file'));
      await tester.pump();
      expect(find.textContaining('quote.pdf'), findsOneWidget);
      await type(tester, 'see this');

      final upload = api.to('POST /api/chat/conversations/1/files').single;
      expect(upload.body, '%PDF-');
      expect(upload.headers['X-Chat-Upload-Token'], 'upload-token');
      expect(upload.headers['X-File-Name'], encodeChatHeader('quote.pdf'));
      expect(upload.headers['X-Caption'], encodeChatHeader('see this'));
      expect(upload.headers['content-length'], 5);
      expect(upload.headers.containsKey('Authorization'), isFalse);
      expect(find.text('see this'), findsOneWidget);
    });

    testWidgets('refuses a file type the server would refuse', (tester) async {
      final file = ChatUpload(
        name: 'run.exe',
        size: 5,
        open: () => Stream.value(const []),
      );
      await pumpInbox(
        tester,
        api,
        '/chat/1',
        overrides: [chatFilePickerProvider.overrideWithValue(() async => file)],
      );
      await tester.tap(find.byTooltip('Attach a file'));
      await tester.pump();
      expect(find.text("This file type can't be sent"), findsOneWidget);
    });

    testWidgets('shows the size limit when a picked file is too large', (
      tester,
    ) async {
      final file = ChatUpload(
        name: 'big.pdf',
        size: 11 * 1024 * 1024,
        open: () => Stream.value(const []),
      );
      await pumpInbox(
        tester,
        api,
        '/chat/1',
        overrides: [chatFilePickerProvider.overrideWithValue(() async => file)],
      );
      await tester.tap(find.byTooltip('Attach a file'));
      await tester.pump();
      expect(find.text('File is too large · 10 MB'), findsOneWidget);
    });
  });

  group('screens', () {
    testWidgets('list: conversations with preview and unread count', (
      tester,
    ) async {
      server.post(ChatServer.other, 'newest words');
      await pumpInbox(tester, api, '/chat');
      expect(find.text('QA Manager'), findsOneWidget);
      expect(find.text('newest words'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('list and thread: loading, then an empty thread', (
      tester,
    ) async {
      final status = api.routes['GET /api/chat/status']!;
      final answer = Completer<void>();
      api.on('GET /api/chat/status', (request) async {
        await answer.future;
        return status(request);
      });
      await pumpInbox(tester, api, '/chat/1');
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      answer.complete();
      await settle(tester);
      expect(find.text('Say hello to start the conversation.'), findsOneWidget);
    });

    testWidgets('list: empty', (tester) async {
      api.ok('GET /api/chat/conversations', {
        'items': <Object>[],
        'total': 0,
        'skip': 0,
        'limit': 50,
      });
      await pumpInbox(tester, api, '/chat');
      expect(find.text('No conversations yet'), findsOneWidget);
    });

    testWidgets('list: a response without items is an error, not empty', (
      tester,
    ) async {
      api.ok('GET /api/chat/conversations', {'total': 0});
      await pumpInbox(tester, api, '/chat');
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('No conversations yet'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('chat turned off says so', (tester) async {
      api.on('GET /api/chat/status', (_) => (404, {'detail': 'Not Found'}));
      await pumpInbox(tester, api, '/chat');
      expect(find.text('Chat is not available'), findsOneWidget);
      expect(find.text('New chat'), findsNothing);
    });

    testWidgets('a failed status can be retried', (tester) async {
      final status = api.routes['GET /api/chat/status']!;
      api.on('GET /api/chat/status', (_) => (503, {'detail': 'Chat is down'}));
      await pumpInbox(tester, api, '/chat');
      expect(find.text('Chat is down'), findsOneWidget);
      api.on('GET /api/chat/status', status);
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(find.text('QA Manager'), findsOneWidget);
    });

    testWidgets('a chat that is not mine shows the server answer', (
      tester,
    ) async {
      await pumpInbox(tester, api, '/chat/99');
      expect(find.text('Not found'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('new chat starts a direct conversation', (tester) async {
      api.ok('GET /api/chat/directory', fixture('chat_directory'));
      api.ok('POST /api/chat/conversations/direct', server.conversation());
      await pumpInbox(tester, api, '/chat/new');
      await tester.tap(find.text('QA Admin'));
      await settle(tester);
      expect(api.to('POST /api/chat/conversations/direct').single.json, {
        'user_id': 1,
      });
      expect(find.byTooltip('Send'), findsOneWidget);
    });

    testWidgets('fits a small phone with large text, in Hindi', (tester) async {
      server
        ..post(ChatServer.other, 'A rather long message ' * 6)
        ..post(ChatServer.me, 'and a reply ' * 6);
      await pumpInbox(
        tester,
        api,
        '/chat/1',
        small: true,
        locale: const Locale('hi'),
      );
      expect(tester.takeException(), isNull);
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
