import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';
import 'package:perioxia_crm/features/auth/presentation/recovery_codes.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

class MfaSetupScreen extends ConsumerStatefulWidget {
  const MfaSetupScreen({super.key});

  @override
  ConsumerState<MfaSetupScreen> createState() => _MfaSetupScreenState();
}

class _MfaSetupScreenState extends ConsumerState<MfaSetupScreen> {
  final _codeCtrl = TextEditingController();
  String? _secret;
  String? _otpauth;
  List<String>? _recovery;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = ref.read(authProvider).setupToken;
      final data = await ref
          .read(authRepositoryProvider)
          .twoFactorSetup(setupToken: token);
      if (!mounted) return;
      setState(() {
        _secret = data['secret'] as String;
        _otpauth = data['otpauth_uri'] as String;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final code = _codeCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter a 6-digit code');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = ref.read(authProvider).setupToken;
      final codes = await ref
          .read(authRepositoryProvider)
          .twoFactorConfirm(code: code, setupToken: token);
      if (mounted) setState(() => _recovery = codes);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _done() {
    if (_recovery != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t(
              'Two-factor authentication is on. Sign in again and enter the code from your authenticator app.',
            ),
          ),
        ),
      );
    }
    ref.read(authProvider.notifier).cancelMfa();
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Enable two-factor')),
        leading: IconButton(
          tooltip: context.t('Back to sign in'),
          icon: const Icon(Icons.arrow_back),
          onPressed: _done,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  context.t(_error!),
                  style: TextStyle(color: context.desk.error),
                ),
              ),
            if (_recovery != null) ...[
              RecoveryCodes(
                codes: _recovery!,
                doneLabel: context.t('Back to sign in'),
                onDone: _done,
              ),
            ] else if (_secret == null) ...[
              Text(
                context.t(
                  'Your company requires two-factor authentication before you can sign in.',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _start,
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.desk.btnFg,
                        ),
                      )
                    : Text(context.t('Generate secret')),
              ),
            ] else ...[
              Text(
                context.t(
                  'Add this secret to Google Authenticator or any TOTP app, then enter a code.',
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                _secret!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  letterSpacing: 1.2,
                ),
              ),
              TextButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _secret!));
                },
                child: Text(context.t('Copy secret')),
              ),
              if (_otpauth != null) ...[
                const SizedBox(height: 8),
                SelectableText(_otpauth!, style: const TextStyle(fontSize: 12)),
                OpenAuthenticatorButton(_otpauth!),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: context.t('6-digit code'),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _confirm,
                child: Text(context.t('Confirm')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
