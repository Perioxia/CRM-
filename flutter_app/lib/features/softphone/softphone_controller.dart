import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/telephony_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/calls/call_lines.dart';
import 'package:perioxia_crm/features/softphone/call_platform.dart';
import 'package:perioxia_crm/features/softphone/softphone_engine.dart';

enum CallStatus { idle, connecting, ringing, open, incoming }

class SoftphoneState {
  const SoftphoneState({
    this.enabled = false,
    this.ready = false,
    this.status = CallStatus.idle,
    this.error = '',
    this.remoteLabel = '',
    this.muted = false,
    this.seconds = 0,
    this.view,
  });

  /// The company has Twilio set up.
  final bool enabled;

  /// Registered, so calls can be placed and received.
  final bool ready;
  final CallStatus status;

  /// An English source string or the server's or SDK's own message.
  final String error;
  final String remoteLabel;
  final bool muted;
  final int seconds;

  /// The SDK's web view, which the host keeps mounted.
  final Widget? view;

  String get elapsed => '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}';

  SoftphoneState copyWith({
    bool? enabled,
    bool? ready,
    CallStatus? status,
    String? error,
    String? remoteLabel,
    bool? muted,
    int? seconds,
    Widget? view,
  }) => SoftphoneState(
    enabled: enabled ?? this.enabled,
    ready: ready ?? this.ready,
    status: status ?? this.status,
    error: error ?? this.error,
    remoteLabel: remoteLabel ?? this.remoteLabel,
    muted: muted ?? this.muted,
    seconds: seconds ?? this.seconds,
    view: view ?? this.view,
  );

  /// The same phone with no call on it.
  SoftphoneState get hungUp =>
      SoftphoneState(enabled: enabled, ready: ready, error: error, view: view);
}

const _rejected =
    'Call failed (31005): Twilio rejected the call. Confirm TwiML App Voice URL is https://crm.perioxia.com/api/telephony/twilio/voice, Dial caller ID is your Twilio number (not a personal mobile), and on trial accounts the destination number is verified in Twilio.';
const _gateway =
    'Softphone gateway error (31005). Check TwiML Voice URL, Twilio caller ID, and trial verified numbers.';
const _unreadableSecrets =
    'Twilio secrets cannot be read on this server. An admin must re-save the Auth Token and API Key Secret under Settings → Telephony (on crm.perioxia.com, not local).';
const _noMicrophone = 'Allow microphone access to make and take calls.';

/// The signed-in person's softphone, mirroring SoftphoneContext.jsx. It lives
/// as long as the session: switching team must not drop a call.
final softphoneProvider = NotifierProvider<SoftphoneController, SoftphoneState>(
  SoftphoneController.new,
);

class SoftphoneController extends Notifier<SoftphoneState> {
  SoftphoneEngine? _engine;
  StreamSubscription<SoftphoneEvent>? _events;
  Timer? _timer;
  CallPlatform _platform = const CallPlatform();
  CallLines _lines = CallLines();

  /// Bumped when the user changes, so late replies are dropped.
  int _session = 0;

  /// Bumped when a call ends, so a slow dial does not bring it back.
  int _call = 0;
  bool _registering = false;

  TelephonyRepository get _repo => ref.read(telephonyRepositoryProvider);

  @override
  SoftphoneState build() {
    final userId = ref.watch(
      authProvider.select((auth) {
        final user = auth.user;
        if (auth.status != AuthStatus.authenticated || user == null) {
          return null;
        }
        return user.isPlatformAdmin ? null : user.id;
      }),
    );
    _platform = ref.watch(callPlatformProvider);
    _lines = ref.watch(callLinesProvider);
    _lines.phoneBusy = () => state.status != CallStatus.idle;
    final session = ++_session;
    _registering = false;
    ref.onDispose(_release);
    if (userId != null) {
      Future.microtask(() {
        if (session == _session) return refresh();
      });
    }
    return const SoftphoneState();
  }

  /// Reads the company setup again and registers if Twilio is configured.
  Future<void> refresh() async {
    final auth = ref.read(authProvider);
    if (_registering ||
        auth.status != AuthStatus.authenticated ||
        auth.user?.isPlatformAdmin != false ||
        state.status != CallStatus.idle) {
      return;
    }
    _registering = true;
    final session = _session;
    final engine = _engine;
    try {
      final connection = await _repo.connection();
      if (session != _session) return;
      if (!connection.twilio.configured) {
        _release();
        state = const SoftphoneState();
        return;
      }
      state = state.copyWith(enabled: true, error: '');
      final token = await _repo.voiceToken();
      if (session != _session) return;
      if (engine != null) {
        await engine.command('updateToken', token);
        await engine.command('register');
        return;
      }
      final created = ref.read(softphoneEngineProvider)();
      _engine = created;
      _events = created.events.listen(_onEvent);
      // Attached first: a web view outside the tree may not run the page.
      state = state.copyWith(view: created.view);
      await created.load();
      if (session != _session) return;
      await created.command('start', token);
    } catch (error) {
      if (session != _session) return;
      // A working phone outlives a failed refresh, for example while offline.
      if (engine != null) {
        state = state.copyWith(error: errorMessage(error));
        return;
      }
      _release();
      final status = error is DioException ? error.response?.statusCode : null;
      state = SoftphoneState(
        error: switch (status) {
          400 => '',
          502 => _unreadableSecrets,
          _ => errorMessage(error),
        },
      );
    } finally {
      if (session == _session) _registering = false;
    }
  }

  Future<void> placeCall({
    int? leadId,
    int? clientId,
    int? dealId,
    required String toPhone,
    String? label,
  }) async {
    if (_engine == null || !state.ready) {
      throw const ApiException(message: 'Softphone is not ready');
    }
    if (state.status != CallStatus.idle) {
      throw const ApiException(message: 'Already on a call');
    }
    if (_lines.chatBusy()) {
      throw const ApiException(message: 'You are already in a call');
    }
    final call = ++_call;
    state = state.copyWith(
      status: CallStatus.connecting,
      error: '',
      remoteLabel: label ?? toPhone,
    );
    try {
      if (!await _platform.requestMicrophone()) {
        throw const ApiException(message: _noMicrophone);
      }
      if (call != _call) return;
      final started = await _repo.startCall(
        leadId: leadId,
        clientId: clientId,
        dealId: dealId,
        toPhone: toPhone,
      );
      if (call != _call) return;
      await _keepAlive();
      await _engine!.command('connect', {
        'To': started.dialTo,
        'CallLogId': '${started.id}',
      });
    } catch (error) {
      if (call == _call) _endCall(error: errorMessage(error));
      rethrow;
    }
  }

  Future<void> accept() async {
    if (state.status != CallStatus.incoming) return;
    final call = _call;
    state = state.copyWith(status: CallStatus.connecting, error: '');
    try {
      if (!await _platform.requestMicrophone()) {
        if (call == _call) await decline(error: _noMicrophone);
        return;
      }
      if (call != _call) return;
      await _keepAlive();
      await _engine!.command('accept');
    } catch (error) {
      if (call == _call) await hangUp(error: errorMessage(error));
    }
  }

  Future<void> decline({String? error}) => _finish('reject', error);

  Future<void> hangUp({String? error}) => _finish('hangup', error);

  Future<void> _finish(String command, String? error) async {
    final engine = _engine;
    _endCall(error: error);
    try {
      await engine?.command(command);
    } catch (failure) {
      state = state.copyWith(error: errorMessage(failure));
    }
  }

  Future<void> toggleMute() async {
    if (state.status != CallStatus.open) return;
    final next = !state.muted;
    try {
      await _engine!.command('mute', next);
      state = state.copyWith(muted: next);
    } catch (error) {
      state = state.copyWith(error: errorMessage(error));
    }
  }

  void dismissError() => state = state.copyWith(error: '');

  /// A call without the foreground service still works while the app is open,
  /// so its failure is shown and the call goes on.
  Future<void> _keepAlive() async {
    final language = ref.read(localeProvider).languageCode;
    try {
      await _platform.startCallService(
        title: translate(language, state.remoteLabel),
        text: translate(language, 'Call in progress'),
      );
    } catch (error) {
      state = state.copyWith(error: errorMessage(error));
    }
  }

  void _onEvent(SoftphoneEvent event) {
    switch (event.type) {
      case 'registered':
        state = state.copyWith(ready: true, error: '');
      case 'unregistered':
        state = state.copyWith(ready: false);
      case 'tokenWillExpire':
        unawaited(_renewToken());
      case 'incoming':
        // Left unanswered, so the company's fallback takes it.
        if (_lines.chatBusy()) return;
        _call++;
        state = state.copyWith(
          status: CallStatus.incoming,
          remoteLabel: event.from ?? 'Incoming call',
          error: '',
        );
      case 'ringing':
        if (state.status == CallStatus.connecting) {
          state = state.copyWith(status: CallStatus.ringing);
        }
      case 'accept':
        if (state.status == CallStatus.idle) return;
        state = state.copyWith(status: CallStatus.open, seconds: 0);
        _timer?.cancel();
        _timer = Timer.periodic(
          const Duration(seconds: 1),
          (_) => state = state.copyWith(seconds: state.seconds + 1),
        );
      case 'ended':
        if (state.status != CallStatus.idle) _endCall();
      case 'callError':
        _endCall(
          error: event.code == 31005
              ? _rejected
              : event.message ?? 'Call error',
        );
      case 'deviceError':
        // A failed register reports twice; the second says nothing.
        if (event.message == null && state.error.isNotEmpty) return;
        state = state.copyWith(
          error: event.code == 31005
              ? _gateway
              : event.message ?? 'Softphone error',
        );
    }
  }

  Future<void> _renewToken() async {
    final session = _session;
    try {
      final token = await _repo.voiceToken();
      if (session == _session) await _engine?.command('updateToken', token);
    } catch (error) {
      if (session == _session) {
        state = state.copyWith(error: errorMessage(error));
      }
    }
  }

  void _endCall({String? error}) {
    _call++;
    _timer?.cancel();
    _timer = null;
    state = state.hungUp.copyWith(error: error);
    unawaited(_stopService());
  }

  Future<void> _stopService() async {
    try {
      await _platform.stopCallService();
    } catch (error) {
      debugPrint('Could not stop the call service: $error');
    }
  }

  /// Ends any call and drops the device.
  void _release() {
    _call++;
    _timer?.cancel();
    _timer = null;
    _events?.cancel();
    _events = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      unawaited(_dispose(engine));
      unawaited(_stopService());
    }
  }

  Future<void> _dispose(SoftphoneEngine engine) async {
    try {
      await engine.dispose();
    } catch (error) {
      debugPrint('Could not close the softphone: $error');
    }
  }
}
