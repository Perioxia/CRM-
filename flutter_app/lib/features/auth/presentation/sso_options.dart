import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/sso.dart';

/// The web login page's other ways in.
class SsoOptions extends ConsumerStatefulWidget {
  const SsoOptions({super.key});

  @override
  ConsumerState<SsoOptions> createState() => _SsoOptionsState();
}

class _SsoOptionsState extends ConsumerState<SsoOptions> {
  final _code = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _company() async {
    final code = _code.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'Enter your company code to use company SSO.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final problem = await checkSaml(ref.read(httpAdapterProvider), code);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _error = problem;
    });
    if (problem == null) {
      context.go('/login/sso?company=${Uri.encodeQueryComponent(code)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Without an answer only company SSO is offered, as on the web.
    final providers = ref
        .watch(ssoProvidersProvider)
        .when(
          data: (value) => value,
          loading: () => (google: false, microsoft: false),
          error: (_, _) => (google: false, microsoft: false),
        );
    final muted = TextStyle(fontSize: 12, color: context.desk.textMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(context.t('or'), style: muted),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        if (providers.microsoft) ...[
          OutlinedButton(
            onPressed: () => context.go('/login/sso?provider=microsoft'),
            child: Text(context.t('Continue with Microsoft')),
          ),
          const SizedBox(height: 8),
        ],
        // Google refuses to sign in inside an app's browser.
        if (providers.google)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.t(
                'Google sign-in works on the website only. Here, use an email code with the same address.',
              ),
              textAlign: TextAlign.center,
              style: muted,
            ),
          ),
        TextField(
          controller: _code,
          maxLength: 8,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            TextInputFormatter.withFunction(
              (_, value) => value.copyWith(text: value.text.toUpperCase()),
            ),
          ],
          decoration: InputDecoration(
            labelText: context.t('Company code'),
            counterText: '',
          ),
          onSubmitted: (_) => _company(),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _checking ? null : _company,
          child: Text(context.t('Company SSO')),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.t(_error!),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.desk.error),
            ),
          ),
      ],
    );
  }
}
