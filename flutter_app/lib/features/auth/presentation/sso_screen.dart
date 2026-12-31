import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/auth/sso.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// A page of our own with no scripts, used to collect the tokens from the
/// cookies before the web app can touch them.
final _handoverPage = Uri.parse(AppConstants.apiBaseUrl)
    .resolve('/api/auth/oauth/providers');

const _collectTokens = '''
fetch('/api/auth/refresh', {
  method: 'POST',
  credentials: 'include',
  headers: {'Content-Type': 'application/json'},
  body: '{}'
}).then(function (response) {
  return response.text().then(function (body) {
    PerioxiaSso.postMessage(JSON.stringify({status: response.status, body: body}));
  });
}).catch(function () {
  PerioxiaSso.postMessage(JSON.stringify({status: 0, body: ''}));
});
''';

/// Google, Microsoft or company SSO, run in an in-app browser.
class SsoScreen extends ConsumerStatefulWidget {
  const SsoScreen({super.key, required this.startPath});

  /// Where the provider flow begins, on the API host.
  final String startPath;

  @override
  ConsumerState<SsoScreen> createState() => _SsoScreenState();
}

class _SsoScreenState extends ConsumerState<SsoScreen> {
  WebViewController? _web;
  bool _handingOver = false;
  bool _collecting = false;
  bool _finished = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      // Nobody signs in on the leftovers of the last person's session.
      await WebViewCookieManager().clearCookies();
      final web = WebViewController();
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.addJavaScriptChannel(
        'PerioxiaSso',
        onMessageReceived: (message) => _onTokens(message.message),
      );
      await web.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) => _see(request.url)
              ? NavigationDecision.prevent
              : NavigationDecision.navigate,
          // Not every redirect asks first.
          onPageStarted: _see,
          onPageFinished: _onPage,
        ),
      );
      await web.loadRequest(
        Uri.parse(AppConstants.apiBaseUrl).resolve(widget.startPath),
      );
      if (mounted) setState(() => _web = web);
    } catch (error) {
      debugPrint('Opening sign-in failed: ${error.runtimeType}');
      _fail('Could not open the sign-in page');
    }
  }

  /// Acts on the server's answer; true when the page must not load.
  bool _see(String url) {
    if (_finished || _handingOver) return false;
    final outcome = ssoOutcome(Uri.parse(url));
    if (outcome == null) return false;
    final auth = ref.read(authProvider.notifier);
    switch (outcome) {
      case SsoSignedIn():
        _handingOver = true;
        unawaited(_web?.loadRequest(_handoverPage));
        setState(() {});
      case SsoNeedsCode(:final mfaToken):
        _finished = true;
        auth.ssoChallenge(mfaToken: mfaToken);
      case SsoNeedsSetup(:final setupToken):
        _finished = true;
        auth.ssoChallenge(setupToken: setupToken);
      case SsoFailed(:final message):
        _fail(message);
    }
    return true;
  }

  Future<void> _onPage(String url) async {
    if (!_handingOver || _collecting || url != _handoverPage.toString()) return;
    _collecting = true;
    try {
      await _web!.runJavaScript(_collectTokens);
    } catch (error) {
      debugPrint('Finishing sign-in failed: ${error.runtimeType}');
      _fail('Sign-in failed. Try again.');
    }
  }

  Future<void> _onTokens(String message) async {
    // Only our own page is listened to: a provider's page sees the channel too.
    if (!_collecting || _finished) return;
    if (await _web?.currentUrl() != _handoverPage.toString()) return;
    _finished = true;
    final reply = jsonDecode(message) as Map<String, dynamic>;
    // The browser must not keep a copy of the refresh token.
    await WebViewCookieManager().clearCookies();
    if (!mounted) return;
    if (reply['status'] != 200) {
      _fail('Sign-in failed. Try again.');
      return;
    }
    final tokens = jsonDecode(reply['body'] as String) as Map<String, dynamic>;
    await ref
        .read(authProvider.notifier)
        .completeSso(
          access: tokens['access_token'] as String,
          refresh: tokens['refresh_token'] as String,
        );
  }

  void _fail(String message) {
    _finished = true;
    if (mounted) setState(() => _error = message);
  }

  @override
  Widget build(BuildContext context) {
    final web = _web;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: context.t('Back to sign in'),
          icon: const Icon(Icons.close),
          onPressed: () => context.go('/login'),
        ),
        title: Text(context.t('Sign in')),
      ),
      body: SafeArea(
        child: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.t(_error!),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.desk.error),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.go('/login'),
                        child: Text(context.t('Back to sign in')),
                      ),
                    ],
                  ),
                ),
              )
            : web == null || _handingOver
            ? const Center(child: CircularProgressIndicator())
            : WebViewWidget(controller: web),
      ),
    );
  }
}
