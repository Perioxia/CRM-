import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The parts of a call that need native code: ringing, staying alive in the
/// background and the permission screen.
class CallDevice {
  const CallDevice();

  static const channel = MethodChannel('perioxia/call');

  Future<void> startRinging() => _invoke('startRinging');
  Future<void> stopRinging() => _invoke('stopRinging');

  /// Android keeps the microphone open in the background only while a service
  /// with a notification is running. [title] and [text] label it.
  Future<void> startCall(String title, String text) =>
      _invoke('startCall', {'title': title, 'text': text});

  Future<void> endCall() => _invoke('endCall');

  /// This app's page in the system settings.
  Future<void> openSettings() => _invoke('openSettings');

  /// A call goes on without these, so a failure is only logged.
  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await channel.invokeMethod<void>(method, arguments);
    } on PlatformException catch (error) {
      debugPrint('Call $method failed: ${error.code}');
    } on MissingPluginException {
      debugPrint('Call $method is not available here');
    }
  }
}

final callDeviceProvider = Provider<CallDevice>((ref) => const CallDevice());
