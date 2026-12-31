import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/calls/call_controller.dart';
import 'package:perioxia_crm/features/calls/call_device.dart';
import 'package:perioxia_crm/features/calls/call_media.dart';
import 'package:perioxia_crm/features/calls/call_overlay.dart';
import 'package:perioxia_crm/features/calls/call_state.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/chat/chat_socket.dart';

import '../inbox/helpers.dart';
import '../ui/fixtures.dart';

class FakePeer implements CallPeer {
  FakePeer(this.onCandidate, this.onLink);

  final void Function(Map<String, dynamic>) onCandidate;
  final void Function(CallLink) onLink;
  final candidates = <Map<String, dynamic>>[];
  bool closed = false;

  @override
  Future<String> createOffer() async => 'offer-sdp';

  @override
  Future<String> answerOffer(String sdp) async => 'answer-sdp';

  @override
  Future<void> acceptAnswer(String sdp) async {}

  @override
  Future<void> addCandidate(Map<String, dynamic> candidate) async =>
      candidates.add(candidate);

  @override
  Future<String?> connectionKind() async => 'relay';

  @override
  Future<void> close() async => closed = true;
}

class FakeMedia implements CallMedia {
  FakePeer? peer;
  List<Map<String, dynamic>>? servers;
  bool muted = false;
  bool speaker = false;
  bool closed = false;

  @override
  Future<CallPeer> connect(
    List<Map<String, dynamic>> iceServers, {
    required void Function(Map<String, dynamic> candidate) onCandidate,
    required void Function(CallLink link) onLink,
  }) async {
    servers = iceServers;
    return peer = FakePeer(onCandidate, onLink);
  }

  @override
  void setMuted(bool value) => muted = value;

  @override
  Future<void> setSpeaker(bool on) async => speaker = on;

  @override
  Future<void> close() async => closed = true;
}

class FakeDevice extends CallDevice {
  final log = <String>[];

  @override
  Future<void> startRinging() async => log.add('ring');

  @override
  Future<void> stopRinging() async => log.add('quiet');

  @override
  Future<void> startCall(String title, String text) async =>
      log.add('start $title · $text');

  @override
  Future<void> endCall() async => log.add('end');

  @override
  Future<void> openSettings() async => log.add('settings');
}

class Rig {
  Rig(this.tester);

  final WidgetTester tester;
  final api = FakeApi();
  final sockets = Sockets();
  final device = FakeDevice();
  final media = <FakeMedia>[];
  String? microphoneProblem;
  late final ProviderContainer container;

  FakeSocket get socket => sockets.last;
  CallController get calls => container.read(callControllerProvider);
  CallState get call => calls.call;

  List<Map<String, dynamic>> get frames =>
      socket.sent.where((f) => '${f['type']}'.startsWith('call.')).toList();

  Future<void> start({bool small = false, Locale? locale}) async {
    FlutterSecureStorage.setMockInitialValues({});
    final server = ChatServer(api);
    api.ok('GET /api/chat/status', {
      ...fixtureMap('chat_status'),
      'calls': {'enabled': true, 'ring_seconds': 45},
    });
    api.ok('GET /api/chat/calls/ice-servers', {
      'ice_servers': [
        {
          'urls': ['stun:stun.example.org:3478'],
        },
      ],
      'relay': false,
    });
    expect(server.messages, isEmpty);
    if (small) {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          httpAdapterProvider.overrideWithValue(api),
          authProvider.overrideWith(
            () => SwitchableAuth(signedIn(AppRole.sales)),
          ),
          chatSocketConnectorProvider.overrideWithValue(sockets.connect),
          callDeviceProvider.overrideWithValue(device),
          callMediaProvider.overrideWithValue(() async {
            final problem = microphoneProblem;
            if (problem != null) throw CallMediaException(problem);
            final opened = FakeMedia();
            media.add(opened);
            return opened;
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: locale,
          supportedLocales: supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const Scaffold(body: Text('screen underneath')),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(small ? 1.3 : 1),
              padding: const EdgeInsets.only(top: 24),
            ),
            child: CallHost(child: child!),
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(
      tester.element(find.text('screen underneath')),
    );
    await settle(tester);
    socket.emit({'type': 'ready', 'user_id': ChatServer.me});
    await settle(tester);
  }

  Future<void> emit(Map<String, Object?> event) async {
    socket.emit(event);
    await settle(tester);
  }

  Future<void> ring() => emit({
    'type': 'call.incoming',
    'call_id': 9,
    'conversation_id': 1,
    'caller': {'id': 2, 'full_name': 'QA Manager With A Rather Long Name'},
  });

  Future<void> dial() async {
    unawaited(calls.startCall(1, 'QA Manager'));
    await settle(tester);
  }

  Future<void> accept() async {
    unawaited(calls.accept());
    await settle(tester);
  }

  /// Ends the timers a finished call leaves behind.
  Future<void> drain() async {
    await tester.pump(const Duration(seconds: 90));
    container.read(chatServiceProvider).dispose();
  }
}

void main() {
  test('call state ignores events for another call', () {
    final ringing = CallState.idle.incoming(1, 5, 'A');
    expect(ringing.accepting(2).phase, CallPhase.incoming);
    expect(ringing.ended('cancelled', 2, DateTime.now()), same(ringing));
    final connecting = ringing.accepting(1);
    expect(connecting.taken(1).phase, CallPhase.idle);
    expect(connecting.answeredBy(1).taken(1).phase, CallPhase.connecting);
    expect(CallState.idle.ended('completed', 1, DateTime.now()).free, isTrue);
  });

  test('durations read as on the web', () {
    expect(formatCallDuration(7), '0:07');
    expect(formatCallDuration(204), '3:24');
    expect(formatCallDuration(3723), '1:02:03');
  });

  test('a relayed connection is told from a direct one', () {
    List<CallStat> stats(String type) => [
      (id: 'T', type: 'transport', values: {'selectedCandidatePairId': 'P'}),
      (
        id: 'P',
        type: 'candidate-pair',
        values: {'localCandidateId': 'L', 'remoteCandidateId': 'R'},
      ),
      (id: 'L', type: 'local-candidate', values: {'candidateType': type}),
      (id: 'R', type: 'remote-candidate', values: {'candidateType': 'host'}),
    ];
    expect(connectionFromStats(stats('relay')), 'relay');
    expect(connectionFromStats(stats('srflx')), 'direct');
    expect(connectionFromStats(const []), isNull);
  });

  testWidgets('placing a call sends the web frames and hangs up', (
    tester,
  ) async {
    final rig = Rig(tester);
    await rig.start();
    await rig.dial();

    final invite = rig.frames.single;
    expect(invite.keys, {'type', 'conversation_id', 'request_id'});
    expect(invite['type'], 'call.invite');
    expect(invite['conversation_id'], 1);
    expect(find.text('Calling…'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(rig.device.log, contains('start Voice call · QA Manager'));

    await rig.emit({
      'type': 'call.outgoing',
      'request_id': invite['request_id'],
      'call_id': 9,
      'conversation_id': 1,
      'callee': {'id': 2, 'full_name': 'QA Manager'},
    });
    await rig.emit({'type': 'call.answered', 'call_id': 9});
    final media = rig.media.single;
    expect(media.servers!.single['urls'], ['stun:stun.example.org:3478']);
    expect(rig.frames.last, {
      'type': 'call.signal',
      'call_id': 9,
      'data': {'kind': 'offer', 'sdp': 'offer-sdp'},
    });

    // A candidate that beats the answer waits for it.
    const candidate = {'candidate': 'c', 'sdpMid': '0', 'sdpMLineIndex': 0};
    await rig.emit({
      'type': 'call.signal',
      'call_id': 9,
      'data': {'kind': 'ice', 'candidate': candidate},
    });
    expect(media.peer!.candidates, isEmpty);
    await rig.emit({
      'type': 'call.signal',
      'call_id': 9,
      'data': {'kind': 'answer', 'sdp': 'answer-sdp'},
    });
    expect(media.peer!.candidates.single, candidate);

    media.peer!.onLink(CallLink.connected);
    await settle(tester);
    expect(rig.call.phase, CallPhase.active);
    expect(rig.frames.last, {
      'type': 'call.report',
      'call_id': 9,
      'connection': 'relay',
    });

    await tester.tap(find.text('Mute'));
    await tester.tap(find.text('Speaker'));
    await settle(tester);
    expect(media.muted, isTrue);
    expect(media.speaker, isTrue);
    expect(find.text('screen underneath'), findsOneWidget);

    await tester.tap(find.text('Hang up'));
    await settle(tester);
    expect(rig.frames.last, {'type': 'call.hangup', 'call_id': 9});
    expect(media.closed, isTrue);
    expect(media.peer!.closed, isTrue);
    expect(rig.device.log.last, 'end');
    expect(find.textContaining('Call ended'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(rig.call.phase, CallPhase.idle);
    await rig.drain();
  });

  testWidgets('an incoming call rings and can be accepted on a small phone', (
    tester,
  ) async {
    final rig = Rig(tester);
    await rig.start(small: true, locale: const Locale('hi'));
    await rig.ring();
    expect(rig.device.log, ['ring']);
    expect(find.text(translate('hi', 'Accept')), findsOneWidget);
    expect(translate('hi', 'Accept'), isNot('Accept'));
    expect(tester.takeException(), isNull);

    await rig.accept();
    expect(rig.device.log, containsAllInOrder(['ring', 'quiet']));
    expect(rig.frames.single, {'type': 'call.accept', 'call_id': 9});
    await rig.emit({'type': 'call.answered', 'call_id': 9});
    await rig.emit({
      'type': 'call.signal',
      'call_id': 9,
      'data': {'kind': 'offer', 'sdp': 'offer-sdp'},
    });
    expect(rig.frames.last['data'], {'kind': 'answer', 'sdp': 'answer-sdp'});
    rig.media.single.peer!.onLink(CallLink.connected);
    await settle(tester);
    expect(tester.takeException(), isNull);

    await rig.emit({'type': 'call.ended', 'call_id': 9, 'status': 'completed'});
    expect(rig.media.single.closed, isTrue);
    await rig.drain();
  });

  testWidgets('declining sends only the decline', (tester) async {
    final rig = Rig(tester);
    await rig.start();
    await rig.ring();
    await tester.tap(find.text('Decline'));
    await settle(tester);
    expect(rig.frames.single, {'type': 'call.decline', 'call_id': 9});
    expect(rig.media, isEmpty);
    expect(rig.device.log, ['ring', 'quiet']);
    await rig.drain();
  });

  testWidgets('a refused microphone says so and offers the settings', (
    tester,
  ) async {
    final rig = Rig(tester);
    await rig.start();
    rig.microphoneProblem = 'mic_blocked';
    await rig.dial();
    expect(rig.frames, isEmpty);
    expect(find.textContaining('Microphone blocked'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    expect(rig.device.log, ['settings']);

    await tester.pump(const Duration(seconds: 11));
    await rig.ring();
    await tester.tap(find.text('Accept'));
    await settle(tester);
    expect(rig.frames.single, {'type': 'call.decline', 'call_id': 9});
    await rig.drain();
  });

  testWidgets('a server refusal is shown', (tester) async {
    final rig = Rig(tester);
    await rig.start();
    await rig.dial();
    await rig.emit({
      'type': 'call.error',
      'request_id': rig.frames.single['request_id'],
      'code': 'rate_limited',
    });
    expect(find.text('Too many calls, please wait a moment'), findsOneWidget);
    expect(rig.media.single.closed, isTrue);
    await rig.drain();
  });

  testWidgets('a call keeps the socket open in the background', (tester) async {
    final rig = Rig(tester);
    await rig.start();
    await rig.ring();
    await rig.accept();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(rig.socket.closed, isFalse);

    // Once it is over, the connection is let go as usual.
    await rig.emit({'type': 'call.ended', 'call_id': 9, 'status': 'completed'});
    expect(rig.socket.closed, isTrue);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    await rig.drain();
  });

  testWidgets('a team switch waits for the call; signing out ends it', (
    tester,
  ) async {
    final rig = Rig(tester);
    await rig.start();
    await rig.ring();
    await rig.accept();
    await rig.emit({'type': 'call.answered', 'call_id': 9});
    final first = rig.socket;

    rig.container.read(dataScopeProvider.notifier).reset();
    await settle(tester);
    expect(first.closed, isFalse);

    (rig.container.read(authProvider.notifier) as SwitchableAuth).set(
      const AuthState(status: AuthStatus.unauthenticated),
    );
    await settle(tester);
    expect(first.sent.last, {'type': 'call.hangup', 'call_id': 9});
    expect(first.closed, isTrue);
    expect(rig.media.single.closed, isTrue);
    expect(find.text('Hang up'), findsNothing);
    await tester.pump(const Duration(seconds: 90));
  });

  testWidgets('losing the connection ends the call', (tester) async {
    final rig = Rig(tester);
    await rig.start();
    await rig.ring();
    await rig.socket.drop();
    await settle(tester);
    expect(find.text('Connection lost — call ended'), findsOneWidget);
    await rig.drain();
  });

  test('a missing native side does not break a call', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await const CallDevice().startRinging();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(CallDevice.channel, (call) async {
          throw PlatformException(code: 'nope');
        });
    await const CallDevice().endCall();
  });
}
