import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Something the Voice SDK reported, see assets/softphone/softphone.js.
class SoftphoneEvent {
  const SoftphoneEvent(this.type, {this.code, this.message, this.from});

  factory SoftphoneEvent.fromJson(Map<String, dynamic> json) => SoftphoneEvent(
    json['type'] as String,
    code: (json['code'] as num?)?.toInt(),
    message: json['message'] as String?,
    from: json['from'] as String?,
  );

  final String type;
  final int? code;
  final String? message;
  final String? from;
}

/// The Twilio Voice device. [view] has to stay mounted while it is in use.
abstract class SoftphoneEngine {
  Stream<SoftphoneEvent> get events;
  Widget get view;

  Future<void> load();

  /// Runs `CrmPhone.<name>(argument)`.
  Future<void> command(String name, [Object? argument]);

  Future<void> dispose();
}

/// Overridden in tests, which have no web view.
final softphoneEngineProvider = Provider<SoftphoneEngine Function()>(
  (ref) => WebViewSoftphoneEngine.new,
);

/// Runs the web app's Voice SDK in a hidden web view. It registers over a
/// socket, so calls ring while the app is running, as they do in the web app.
class WebViewSoftphoneEngine implements SoftphoneEngine {
  WebViewSoftphoneEngine() {
    final PlatformWebViewControllerCreationParams params =
        defaultTargetPlatform == TargetPlatform.iOS
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const {},
          )
        : const PlatformWebViewControllerCreationParams();
    _controller = WebViewController.fromPlatformCreationParams(
      params,
      onPermissionRequest: (request) {
        final onlyMicrophone = request.types.every(
          (type) => type == WebViewPermissionResourceType.microphone,
        );
        onlyMicrophone ? request.grant() : request.deny();
      },
    );
  }

  /// A secure origin, which the microphone needs. Nothing is fetched from it.
  static const _origin = 'https://localhost/';

  late final WebViewController _controller;
  final _events = StreamController<SoftphoneEvent>.broadcast();

  @override
  Stream<SoftphoneEvent> get events => _events.stream;

  @override
  Widget get view => WebViewWidget(controller: _controller);

  @override
  Future<void> load() async {
    final loaded = Completer<void>();
    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      await platform.setMediaPlaybackRequiresUserGesture(false);
    }
    await _controller.addJavaScriptChannel(
      'CrmPhoneEvents',
      onMessageReceived: (message) {
        if (_events.isClosed) return;
        _events.add(
          SoftphoneEvent.fromJson(
            jsonDecode(message.message) as Map<String, dynamic>,
          ),
        );
      },
    );
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) => request.url.startsWith(_origin)
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onPageFinished: (_) {
          if (!loaded.isCompleted) loaded.complete();
        },
      ),
    );
    final sdk = await rootBundle.loadString('assets/softphone/twilio.min.js');
    final bridge = await rootBundle.loadString('assets/softphone/softphone.js');
    await _controller.loadHtmlString(
      '<!DOCTYPE html><meta charset="utf-8">'
      '<script>$sdk</script><script>$bridge</script>',
      baseUrl: _origin,
    );
    await loaded.future.timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> command(String name, [Object? argument]) =>
      _controller.runJavaScript(
        'CrmPhone.$name(${argument == null ? '' : jsonEncode(argument)});',
      );

  @override
  Future<void> dispose() async {
    await command('destroy');
    await _events.close();
  }
}
