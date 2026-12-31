import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:perioxia_crm/features/calls/call_state.dart';

/// The microphone could not be opened; [reason] is a `callEndedMessage` key.
class CallMediaException implements Exception {
  const CallMediaException(this.reason);
  final String reason;
}

enum CallLink { connected, disconnected, failed }

/// Opens the microphone for one call.
typedef CallMediaOpener = Future<CallMedia> Function();

/// The open microphone of one call.
abstract class CallMedia {
  Future<CallPeer> connect(
    List<Map<String, dynamic>> iceServers, {
    required void Function(Map<String, dynamic> candidate) onCandidate,
    required void Function(CallLink link) onLink,
  });

  void setMuted(bool muted);
  Future<void> setSpeaker(bool on);
  Future<void> close();
}

/// The audio connection to the other person. Session descriptions and
/// candidates have the shape the browser sends them in.
abstract class CallPeer {
  Future<String> createOffer();
  Future<String> answerOffer(String sdp);
  Future<void> acceptAnswer(String sdp);
  Future<void> addCandidate(Map<String, dynamic> candidate);

  /// `relay`, `direct`, or null when not known yet.
  Future<String?> connectionKind();
  Future<void> close();
}

final callMediaProvider = Provider<CallMediaOpener>((ref) => openCallMedia);

Future<CallMedia> openCallMedia() async {
  try {
    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': true,
        'noiseSuppression': true,
        'autoGainControl': true,
      },
      'video': false,
    });
    return _WebRtcMedia(stream);
  } catch (error) {
    // The plugin reports failures as strings naming the browser error.
    final text = '$error';
    debugPrint('Opening the microphone failed: ${error.runtimeType}');
    throw CallMediaException(
      text.contains('NotAllowedError') || text.contains('Permission')
          ? 'mic_blocked'
          : text.contains('NotFoundError')
          ? 'no_mic'
          : 'mic_unavailable',
    );
  }
}

class _WebRtcMedia implements CallMedia {
  _WebRtcMedia(this._stream);

  final MediaStream _stream;

  @override
  Future<CallPeer> connect(
    List<Map<String, dynamic>> iceServers, {
    required void Function(Map<String, dynamic> candidate) onCandidate,
    required void Function(CallLink link) onLink,
  }) async {
    final connection = await createPeerConnection({
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    });
    for (final track in _stream.getAudioTracks()) {
      await connection.addTrack(track, _stream);
    }
    connection.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        onCandidate(Map<String, dynamic>.from(candidate.toMap() as Map));
      }
    };
    // Remote audio plays by itself on a phone.
    connection.onConnectionState = (state) {
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          onLink(CallLink.connected);
        case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
          onLink(CallLink.disconnected);
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
          onLink(CallLink.failed);
        default:
          break;
      }
    };
    return _WebRtcPeer(connection);
  }

  @override
  void setMuted(bool muted) {
    for (final track in _stream.getAudioTracks()) {
      track.enabled = !muted;
    }
  }

  @override
  Future<void> setSpeaker(bool on) => Helper.setSpeakerphoneOn(on);

  @override
  Future<void> close() async {
    for (final track in _stream.getTracks()) {
      await track.stop();
    }
    await _stream.dispose();
  }
}

const _audioOnly = {
  'mandatory': {'OfferToReceiveAudio': true, 'OfferToReceiveVideo': false},
  'optional': <Object>[],
};

class _WebRtcPeer implements CallPeer {
  _WebRtcPeer(this._connection);

  final RTCPeerConnection _connection;

  @override
  Future<String> createOffer() async {
    final offer = await _connection.createOffer(_audioOnly);
    await _connection.setLocalDescription(offer);
    return offer.sdp!;
  }

  @override
  Future<String> answerOffer(String sdp) async {
    await _connection.setRemoteDescription(RTCSessionDescription(sdp, 'offer'));
    final answer = await _connection.createAnswer(_audioOnly);
    await _connection.setLocalDescription(answer);
    return answer.sdp!;
  }

  @override
  Future<void> acceptAnswer(String sdp) =>
      _connection.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));

  @override
  Future<void> addCandidate(Map<String, dynamic> candidate) =>
      _connection.addCandidate(
        RTCIceCandidate(
          candidate['candidate'] as String?,
          candidate['sdpMid'] as String?,
          candidate['sdpMLineIndex'] as int?,
        ),
      );

  @override
  Future<String?> connectionKind() async {
    final stats = await _connection.getStats();
    return connectionFromStats([
      for (final report in stats)
        (id: report.id, type: report.type, values: report.values),
    ]);
  }

  @override
  Future<void> close() => _connection.close();
}
