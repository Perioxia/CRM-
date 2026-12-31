import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/calls/call_device.dart';
import 'package:perioxia_crm/features/calls/call_lines.dart';
import 'package:perioxia_crm/features/calls/call_media.dart';
import 'package:perioxia_crm/features/calls/call_state.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';

const _connectTimeout = Duration(seconds: 15);
const _endedVisible = Duration(milliseconds: 3500);

/// Long enough to reach the settings button.
const _blockedVisible = Duration(seconds: 10);

/// The server ends unanswered calls itself; if that never arrives, this phone
/// stops ringing a little later.
const _ringMargin = 15;

/// The server list is the same for every call and its endpoint is rate limited.
const _iceReuse = Duration(minutes: 10);

/// The 1-to-1 voice call of this phone, as the web app's `CallContext`. Audio
/// goes between the two devices; the chat socket only carries the call setup.
class CallController extends ChangeNotifier {
  CallController({
    required this._chat,
    required this._repo,
    required this._openMedia,
    required this._device,
    required this._serviceLabel,
    required this._phoneBusy,
  }) {
    _events = _chat.events.listen(_onEvent);
  }

  final ChatService _chat;
  final ChatRepository _repo;
  final CallMediaOpener _openMedia;
  final CallDevice _device;

  /// Title and text of the ongoing-call notification.
  final (String, String) Function(String peer) _serviceLabel;

  final bool Function() _phoneBusy;

  late final StreamSubscription<ChatEvent> _events;

  CallState _call = CallState.idle;
  CallState get call => _call;

  bool muted = false;
  bool speaker = false;

  CallMedia? _media;
  CallPeer? _peer;
  CallLink? _link;
  bool _remoteSet = false;
  bool _reported = false;
  bool _serviceRunning = false;
  final _pendingIce = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _ice = const [];
  DateTime? _iceAt;

  /// An invite cancelled before the server named the call.
  String? _cancelRequest;

  /// Grows whenever the call's resources are let go, so that work still waiting
  /// on one of them can tell it is no longer wanted.
  int _epoch = 0;

  Timer? _failTimer;
  Timer? _resetTimer;
  Timer? _ringTimer;
  bool _disposed = false;

  bool get enabled => _chat.info?.callsEnabled ?? false;
  bool get canCall => enabled && _chat.live && _call.free && !_phoneBusy();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _set(CallState next) {
    final previous = _call;
    if (identical(next, previous)) return;
    _call = next;
    if (next.phase != previous.phase || next.callId != previous.callId) {
      _armRingLimit();
    }
    if (next.phase == CallPhase.incoming &&
        previous.phase != CallPhase.incoming) {
      unawaited(_device.startRinging());
    } else if (next.phase != CallPhase.incoming &&
        previous.phase == CallPhase.incoming) {
      unawaited(_device.stopRinging());
    }
    _chat.inCall = !next.free;
    _notify();
  }

  /// Nobody keeps ringing for ever if the server's answer never arrives.
  void _armRingLimit() {
    _ringTimer?.cancel();
    final phase = _call.phase;
    if (phase != CallPhase.outgoing && phase != CallPhase.incoming) return;
    final seconds = (_chat.info?.ringSeconds ?? 45) + _ringMargin;
    _ringTimer = Timer(Duration(seconds: seconds), () {
      final callId = _call.callId;
      if (phase == CallPhase.outgoing) {
        callId == null
            ? _cancelRequest = _call.requestId
            : _send('call.cancel', callId);
      }
      _showEnded('missed', callId);
    });
  }

  bool _send(
    String type,
    int callId, [
    Map<String, Object?> extra = const {},
  ]) => _chat.sendFrame({'type': type, 'call_id': callId, ...extra});

  /// Lets go of the microphone, the connection and the timers of a call.
  void _release() {
    _epoch++;
    _failTimer?.cancel();
    final peer = _peer;
    final media = _media;
    _peer = null;
    _media = null;
    _link = null;
    _remoteSet = false;
    _reported = false;
    _pendingIce.clear();
    muted = false;
    speaker = false;
    unawaited(_close(peer, media));
    if (_serviceRunning) {
      _serviceRunning = false;
      unawaited(_device.endCall());
    }
  }

  Future<void> _close(CallPeer? peer, CallMedia? media) async {
    try {
      await peer?.close();
      await media?.close();
    } catch (error) {
      debugPrint('Closing the call failed: ${error.runtimeType}');
    }
  }

  void _scheduleReset() {
    _resetTimer?.cancel();
    _resetTimer = Timer(
      _call.reason == 'mic_blocked' ? _blockedVisible : _endedVisible,
      () => _set(CallState.idle),
    );
  }

  void _showEnded(String reason, int? callId) {
    final next = _call.ended(reason, callId, DateTime.now());
    if (identical(next, _call)) return;
    _release();
    _set(next);
    _scheduleReset();
  }

  void dismissEnded() {
    if (_call.phase != CallPhase.ended) return;
    _resetTimer?.cancel();
    _set(CallState.idle);
  }

  Future<void> openSettings() => _device.openSettings();

  Future<void> _loadIce() async {
    final at = _iceAt;
    if (at != null && DateTime.now().difference(at) < _iceReuse) return;
    try {
      _ice = await _repo.iceServers();
      _iceAt = DateTime.now();
    } catch (error) {
      // A failed refresh keeps the last list.
      if (at == null) rethrow;
      debugPrint('Refreshing call servers failed: ${error.runtimeType}');
    }
  }

  /// Opens the microphone and starts the background service. Null when the
  /// call was given up meanwhile.
  Future<CallMedia?> _openFor(int epoch) async {
    final media = await _openMedia();
    if (epoch != _epoch) {
      await _close(null, media);
      return null;
    }
    _media = media;
    final (title, text) = _serviceLabel(_call.peerName ?? '');
    _serviceRunning = true;
    await _device.startCall(title, text);
    await media.setSpeaker(false);
    await _loadIce();
    return epoch == _epoch ? media : null;
  }

  Future<void> startCall(int conversationId, String peerName) async {
    if (!canCall) return;
    _resetTimer?.cancel();
    final requestId = newClientMsgId();
    _set(_call.dial(requestId, conversationId, peerName));
    final epoch = _epoch;
    try {
      if (await _openFor(epoch) == null) return;
    } catch (error) {
      if (epoch != _epoch) return;
      _release();
      _set(
        _call.refused(
          requestId,
          error is CallMediaException ? error.reason : 'failed',
          DateTime.now(),
        ),
      );
      _scheduleReset();
      return;
    }
    final sent = _chat.sendFrame({
      'type': 'call.invite',
      'conversation_id': conversationId,
      'request_id': requestId,
    });
    if (!sent) _showEnded('connection_lost', null);
  }

  Future<void> accept() async {
    final callId = _call.callId;
    if (_call.phase != CallPhase.incoming || callId == null) return;
    _set(_call.accepting(callId));
    final epoch = _epoch;
    try {
      final media = await _openFor(epoch);
      if (media == null) return;
      if (!await _createPeer(media, callId, epoch)) return;
    } catch (error) {
      if (epoch != _epoch) return;
      _send('call.decline', callId);
      _showEnded(error is CallMediaException ? error.reason : 'failed', callId);
      return;
    }
    if (!_send('call.accept', callId)) _showEnded('connection_lost', callId);
  }

  void decline() {
    final callId = _call.callId;
    if (_call.phase != CallPhase.incoming || callId == null) return;
    _send('call.decline', callId);
    _release();
    _set(CallState.idle);
  }

  void hangUp() {
    final callId = _call.callId;
    switch (_call.phase) {
      case CallPhase.outgoing:
        callId == null
            ? _cancelRequest = _call.requestId
            : _send('call.cancel', callId);
        _showEnded('cancelled', callId);
      case CallPhase.connecting || CallPhase.active:
        if (callId != null) _send('call.hangup', callId);
        _showEnded('completed', callId);
      default:
        break;
    }
  }

  void toggleMute() {
    final media = _media;
    if (media == null) return;
    muted = !muted;
    media.setMuted(muted);
    _notify();
  }

  Future<void> toggleSpeaker() async {
    final media = _media;
    if (media == null) return;
    speaker = !speaker;
    _notify();
    await media.setSpeaker(speaker);
  }

  Future<bool> _createPeer(CallMedia media, int callId, int epoch) async {
    final peer = await media.connect(
      _ice,
      onCandidate: (candidate) {
        if (epoch != _epoch) return;
        _send('call.signal', callId, {
          'data': {'kind': 'ice', 'candidate': candidate},
        });
      },
      onLink: (link) {
        if (epoch == _epoch) _onLink(callId, link);
      },
    );
    if (epoch != _epoch) {
      await _close(peer, null);
      return false;
    }
    _peer = peer;
    _armConnectTimeout(callId);
    return true;
  }

  void _armConnectTimeout(int callId) {
    _failTimer?.cancel();
    _failTimer = Timer(_connectTimeout, () {
      if (_link != CallLink.connected) _fail(callId);
    });
  }

  void _fail(int callId) {
    _send('call.report', callId, {'connection': 'failed'});
    _showEnded('failed', callId);
  }

  void _onLink(int callId, CallLink link) {
    _link = link;
    switch (link) {
      case CallLink.connected:
        _failTimer?.cancel();
        _set(_call.connected(callId, DateTime.now()));
        unawaited(_reportConnection(callId));
      case CallLink.disconnected:
        _set(_call.lostAudio(callId));
        _armConnectTimeout(callId);
      case CallLink.failed:
        _fail(callId);
    }
  }

  Future<void> _reportConnection(int callId) async {
    final peer = _peer;
    if (_reported || !_call.caller || peer == null) return;
    _reported = true;
    try {
      final kind = await peer.connectionKind();
      if (kind != null) {
        _send('call.report', callId, {'connection': kind});
      }
    } catch (error) {
      debugPrint('Reading call statistics failed: ${error.runtimeType}');
      _reported = false;
    }
  }

  Future<void> _offer(int callId) async {
    final media = _media;
    final epoch = _epoch;
    if (media == null) return;
    try {
      if (!await _createPeer(media, callId, epoch)) return;
      final sdp = await _peer!.createOffer();
      if (epoch != _epoch) return;
      _send('call.signal', callId, {
        'data': {'kind': 'offer', 'sdp': sdp},
      });
    } catch (error) {
      debugPrint('Starting the call audio failed: ${error.runtimeType}');
      if (epoch == _epoch) _fail(callId);
    }
  }

  Future<void> _onSignal(int callId, Map<String, dynamic> data) async {
    final peer = _peer;
    final epoch = _epoch;
    if (peer == null || _call.callId != callId) return;
    try {
      final sdp = data['sdp'];
      final candidate = data['candidate'];
      if (data['kind'] == 'offer' && sdp is String) {
        final answer = await peer.answerOffer(sdp);
        if (epoch != _epoch) return;
        await _flushIce(peer);
        _send('call.signal', callId, {
          'data': {'kind': 'answer', 'sdp': answer},
        });
      } else if (data['kind'] == 'answer' && sdp is String) {
        await peer.acceptAnswer(sdp);
        if (epoch != _epoch) return;
        await _flushIce(peer);
      } else if (data['kind'] == 'ice' && candidate is Map) {
        final value = Map<String, dynamic>.from(candidate);
        _remoteSet ? await _addCandidate(peer, value) : _pendingIce.add(value);
      }
    } catch (error) {
      debugPrint('Call setup failed: ${error.runtimeType}');
      if (epoch == _epoch) _fail(callId);
    }
  }

  Future<void> _flushIce(CallPeer peer) async {
    _remoteSet = true;
    final queued = [..._pendingIce];
    _pendingIce.clear();
    for (final candidate in queued) {
      await _addCandidate(peer, candidate);
    }
  }

  /// One unusable candidate does not end the call.
  Future<void> _addCandidate(
    CallPeer peer,
    Map<String, dynamic> candidate,
  ) async {
    try {
      await peer.addCandidate(candidate);
    } catch (error) {
      debugPrint('A call candidate was refused: ${error.runtimeType}');
    }
  }

  void _onEvent(ChatEvent event) {
    switch (event) {
      case ChatCallFrame(:final frame):
        _onFrame(frame);
      case ChatSocketLost():
        if (!_call.free) _showEnded('connection_lost', _call.callId);
      case ChatClosing():
        // Signing out ends the call; the other side is told while still able.
        hangUp();
        _release();
        _resetTimer?.cancel();
        _iceAt = null;
        _set(CallState.idle);
      default:
        break;
    }
  }

  void _onFrame(Map<String, dynamic> frame) {
    final type = frame['type'];
    final requestId = frame['request_id'] as String?;
    if (type == 'call.error') {
      if (_call.phase != CallPhase.outgoing || _call.requestId != requestId) {
        return;
      }
      _release();
      _set(_call.refused(requestId, frame['code'] as String, DateTime.now()));
      _scheduleReset();
      return;
    }
    final callId = frame['call_id'] as int;
    switch (type) {
      case 'call.outgoing':
        if (_cancelRequest != null && _cancelRequest == requestId) {
          _cancelRequest = null;
          _send('call.cancel', callId);
        } else {
          _set(_call.named(requestId, callId));
        }
      case 'call.incoming':
        // Left ringing, so it can still be answered elsewhere.
        if (!_call.free || _phoneBusy()) return;
        _resetTimer?.cancel();
        final caller = frame['caller'] as Map<String, dynamic>;
        _set(
          _call.incoming(
            callId,
            frame['conversation_id'] as int,
            caller['full_name'] as String,
          ),
        );
      case 'call.taken':
        // Answered on another device: close quietly, never report a failure
        // against the call that device is now in.
        final next = _call.taken(callId);
        if (identical(next, _call)) return;
        _release();
        _set(next);
      case 'call.answered':
        if (_call.callId != callId) return;
        _set(_call.answeredBy(callId));
        if (_call.caller) unawaited(_offer(callId));
      case 'call.signal':
        final data = frame['data'];
        if (data is Map<String, dynamic>) unawaited(_onSignal(callId, data));
      case 'call.ended':
        if (_call.callId == callId) {
          _showEnded(frame['status'] as String, callId);
        }
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _release();
    _disposed = true;
    _events.cancel();
    _resetTimer?.cancel();
    _ringTimer?.cancel();
    _chat.inCall = false;
    if (_call.phase == CallPhase.incoming) unawaited(_device.stopRinging());
    super.dispose();
  }
}

/// Lives with the chat connection, so a call keeps going while moving between
/// screens and ends with the sign-in.
final callControllerProvider = Provider<CallController>((ref) {
  final lines = ref.watch(callLinesProvider);
  final controller = CallController(
    chat: ref.watch(chatServiceProvider),
    repo: ref.read(chatRepositoryProvider),
    openMedia: ref.watch(callMediaProvider),
    device: ref.watch(callDeviceProvider),
    serviceLabel: (peer) {
      final language = ref.read(localeProvider).languageCode;
      return (translate(language, 'Voice call'), peer);
    },
    phoneBusy: () => lines.phoneBusy(),
  );
  lines.chatBusy = () => !controller.call.free;
  ref.onDispose(() {
    lines.chatBusy = () => false;
    controller.dispose();
  });
  return controller;
});
