import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final callPlatformProvider = Provider<CallPlatform>(
  (ref) => const CallPlatform(),
);

/// The native side of a call, in MainActivity.kt and CallService.kt. iOS asks
/// for the microphone itself when the call starts, and keeps the call running
/// through the `audio` background mode.
class CallPlatform {
  const CallPlatform();

  static const _channel = MethodChannel('perioxia/softphone');

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  Future<bool> requestMicrophone() async =>
      !_android || (await _channel.invokeMethod<bool>('requestMicrophone'))!;

  /// Keeps the microphone working while the app is in the background.
  /// The words of its notification arrive already translated.
  Future<void> startCallService({
    required String title,
    required String text,
    required String channel,
  }) async {
    if (!_android) return;
    await _channel.invokeMethod<void>('startCallService', {
      'title': title,
      'text': text,
      'channel': channel,
    });
  }

  Future<void> stopCallService() async {
    if (!_android) return;
    await _channel.invokeMethod<void>('stopCallService');
  }
}
