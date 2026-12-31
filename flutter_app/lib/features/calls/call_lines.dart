import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Chat calls and the softphone share one microphone, so each asks whether the
/// other is busy before it rings or dials.
class CallLines {
  bool Function() chatBusy = _idle;
  bool Function() phoneBusy = _idle;

  static bool _idle() => false;
}

final callLinesProvider = Provider<CallLines>((ref) => CallLines());
