/// The web app's 1-to-1 call rules (`lib/chatCalls.cjs`), without any platform
/// code.
library;

enum CallPhase { idle, outgoing, incoming, connecting, active, ended }

/// Idle → outgoing or incoming → connecting → active → ended. Events from the
/// server only apply to the call they name, so stale ones cannot disturb a new
/// call.
class CallState {
  const CallState({
    this.phase = CallPhase.idle,
    this.callId,
    this.requestId,
    this.conversationId,
    this.peerName,
    this.caller = false,
    this.answered = false,
    this.startedAt,
    this.endedAt,
    this.reconnecting = false,
    this.reason,
  });

  static const idle = CallState();

  final CallPhase phase;
  final int? callId;

  /// Names my invite until the server gives the call a number.
  final String? requestId;
  final int? conversationId;
  final String? peerName;

  /// Whether this side placed the call.
  final bool caller;

  /// The server has confirmed that this phone is in the call.
  final bool answered;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final bool reconnecting;

  /// Why it ended: a server status or a local problem.
  final String? reason;

  bool get free => phase == CallPhase.idle || phase == CallPhase.ended;

  CallState copyWith({
    CallPhase? phase,
    int? callId,
    bool? answered,
    DateTime? startedAt,
    bool? reconnecting,
  }) => CallState(
    phase: phase ?? this.phase,
    callId: callId ?? this.callId,
    requestId: requestId,
    conversationId: conversationId,
    peerName: peerName,
    caller: caller,
    answered: answered ?? this.answered,
    startedAt: startedAt ?? this.startedAt,
    reconnecting: reconnecting ?? this.reconnecting,
  );

  CallState dial(String requestId, int conversationId, String peerName) => free
      ? CallState(
          phase: CallPhase.outgoing,
          requestId: requestId,
          conversationId: conversationId,
          peerName: peerName,
          caller: true,
        )
      : this;

  CallState named(String? requestId, int callId) =>
      phase == CallPhase.outgoing && this.requestId == requestId
      ? copyWith(callId: callId)
      : this;

  CallState incoming(int callId, int conversationId, String peerName) => free
      ? CallState(
          phase: CallPhase.incoming,
          callId: callId,
          conversationId: conversationId,
          peerName: peerName,
        )
      : this;

  CallState accepting(int callId) =>
      phase == CallPhase.incoming && this.callId == callId
      ? copyWith(phase: CallPhase.connecting)
      : this;

  CallState answeredBy(int callId) =>
      this.callId == callId &&
          (phase == CallPhase.outgoing || phase == CallPhase.connecting)
      ? copyWith(phase: CallPhase.connecting, answered: true)
      : this;

  CallState connected(int callId, DateTime at) =>
      this.callId == callId &&
          (phase == CallPhase.connecting || phase == CallPhase.active)
      ? copyWith(
          phase: CallPhase.active,
          startedAt: startedAt ?? at,
          reconnecting: false,
        )
      : this;

  CallState lostAudio(int callId) =>
      this.callId == callId && phase == CallPhase.active
      ? copyWith(reconnecting: true)
      : this;

  /// Answered on another of my devices: a ringing phone, or one whose own answer
  /// lost the race, steps aside.
  CallState taken(int callId) {
    if (this.callId != callId) return this;
    return phase == CallPhase.incoming ||
            (phase == CallPhase.connecting && !answered)
        ? idle
        : this;
  }

  CallState ended(String reason, int? callId, DateTime at) {
    if (callId != null && this.callId != callId) return this;
    if (phase == CallPhase.idle) return this;
    return CallState(
      phase: CallPhase.ended,
      callId: this.callId,
      peerName: peerName,
      caller: caller,
      reason: reason,
      startedAt: startedAt,
      endedAt: at,
    );
  }

  /// The server refused my invite.
  CallState refused(String? requestId, String reason, DateTime at) {
    if (phase != CallPhase.outgoing) return this;
    if (requestId != null && this.requestId != requestId) return this;
    return ended(reason, null, at);
  }
}

/// 7 → "0:07", 204 → "3:24", 3723 → "1:02:03".
String formatCallDuration(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final rest = '${total % 60}'.padLeft(2, '0');
  return hours > 0
      ? '$hours:${'$minutes'.padLeft(2, '0')}:$rest'
      : '$minutes:$rest';
}

/// What to say when a call ends. An English source for `context.t`.
String callEndedMessage(String? reason, {required bool caller}) =>
    switch (reason) {
      'completed' => 'Call ended',
      'missed' => caller ? 'No answer' : 'Missed call',
      'unavailable' => caller ? 'Not available right now' : 'Call ended',
      'busy' => 'Busy on another call',
      'cancelled' => caller ? 'Call cancelled' : 'Call ended',
      'declined' => 'Call declined',
      'failed' => "Couldn't connect the call",
      'interrupted' => 'Call ended',
      'mic_blocked' => 'Microphone blocked — allow microphone access in your phone settings to call',
      'no_mic' => 'No microphone found',
      'mic_unavailable' =>
        "Microphone unavailable — check your phone's microphone settings",
      'busy_self' => 'You are already in a call',
      'not_found' => 'This chat is not available',
      'deactivated' => 'This person has been deactivated',
      'rate_limited' => 'Too many calls, please wait a moment',
      'connection_lost' => 'Connection lost — call ended',
      _ => 'Call ended',
    };

/// One entry of a WebRTC statistics report.
typedef CallStat = ({String id, String type, Map<dynamic, dynamic> values});

/// `relay` when the pair in use goes through a TURN relay, `direct` otherwise,
/// or null while no pair has succeeded.
String? connectionFromStats(Iterable<CallStat> stats) {
  final byId = {for (final stat in stats) stat.id: stat};
  CallStat? pair;
  for (final stat in byId.values) {
    final selected = stat.values['selectedCandidatePairId'];
    if (stat.type == 'transport' && selected != null) {
      pair = byId[selected] ?? pair;
    }
  }
  final pairs = byId.values.where((s) => s.type == 'candidate-pair').toList();
  pair ??= pairs.where((s) => s.values['selected'] == true).firstOrNull;
  pair ??= pairs
      .where(
        (s) =>
            s.values['state'] == 'succeeded' && s.values['nominated'] == true,
      )
      .firstOrNull;
  if (pair == null) {
    // Neither is reported by every engine: take the busiest working pair.
    var busiest = -1.0;
    for (final stat in pairs) {
      if (stat.values['state'] != 'succeeded') continue;
      final bytes =
          ((stat.values['bytesReceived'] as num?) ?? 0).toDouble() +
          ((stat.values['bytesSent'] as num?) ?? 0).toDouble();
      if (bytes > busiest) {
        busiest = bytes;
        pair = stat;
      }
    }
  }
  if (pair == null) return null;
  final ends = [
    byId[pair.values['localCandidateId']],
    byId[pair.values['remoteCandidateId']],
  ].nonNulls;
  if (ends.isEmpty) return null;
  return ends.any((c) => c.values['candidateType'] == 'relay')
      ? 'relay'
      : 'direct';
}
