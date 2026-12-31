import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

final _twoFactorStatusProvider = FutureProvider.autoDispose<bool>(
  (ref) async =>
      (await ref.watch(authRepositoryProvider).twoFactorStatus())['enabled']
          as bool,
);

class TwoFactorSettingsScreen extends ConsumerStatefulWidget {
  const TwoFactorSettingsScreen({super.key});

  @override
  ConsumerState<TwoFactorSettingsScreen> createState() =>
      _TwoFactorSettingsScreenState();
}

class _TwoFactorSettingsScreenState
    extends ConsumerState<TwoFactorSettingsScreen> {
  final _code = TextEditingController();
  final _password = TextEditingController();
  ({String secret, String uri})? _setup;
  List<String>? _recovery;

  @override
  void dispose() {
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final data = await ref.read(authRepositoryProvider).twoFactorSetup();
    if (!mounted) return;
    setState(
      () => _setup = (
        secret: data['secret'] as String,
        uri: data['otpauth_uri'] as String,
      ),
    );
  }

  Future<void> _confirm() async {
    final codes = await ref
        .read(authRepositoryProvider)
        .twoFactorConfirm(code: _code.text.trim());
    if (!mounted) return;
    setState(() {
      _recovery = codes;
      _setup = null;
    });
    ref.invalidate(_twoFactorStatusProvider);
  }

  Future<void> _disable(WriteRunner run) async {
    final ok = await confirmAction(
      context,
      title: context.t('Disable two-factor?'),
      message: context.t(
        'Your account will be protected by the password only.',
      ),
      confirm: context.t('Disable 2FA'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await run(
      () => ref.read(authRepositoryProvider).twoFactorDisable(_password.text),
      success: 'Two-factor authentication is off',
      onSuccess: () {
        _password.clear();
        setState(() => _recovery = null);
        ref.invalidate(_twoFactorStatusProvider);
      },
    );
  }

  List<Widget> _enabledControls(BuildContext context, WriteRunner? run) => [
    TextField(
      controller: _password,
      obscureText: true,
      decoration: InputDecoration(labelText: context.t('Password to disable')),
    ),
    const SizedBox(height: 12),
    OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: context.desk.error,
      ),
      onPressed: run == null ? null : () => _disable(run),
      child: Text(context.t('Disable 2FA')),
    ),
  ];

  List<Widget> _setupControls(BuildContext context, WriteRunner? run) {
    final setup = _setup;
    if (setup == null) {
      return [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: run == null ? null : () => run(_start),
          child: Text(context.t('Enable 2FA')),
        ),
      ];
    }
    return [
      Text(
        context.t(
          'Add this secret to Google Authenticator or any TOTP app, then enter a code.',
        ),
      ),
      const SizedBox(height: 12),
      SelectableText(
        setup.secret,
        style: const TextStyle(fontFamily: 'monospace'),
      ),
      TextButton(
        onPressed: () => Clipboard.setData(ClipboardData(text: setup.secret)),
        child: Text(context.t('Copy secret')),
      ),
      SelectableText(setup.uri, style: const TextStyle(fontSize: 12)),
      const SizedBox(height: 12),
      TextField(
        controller: _code,
        keyboardType: TextInputType.number,
        maxLength: 6,
        decoration: InputDecoration(
          labelText: context.t('6-digit code'),
          counterText: '',
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
        onPressed: run == null ? null : () => run(_confirm),
        child: Text(context.t('Confirm')),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Two-factor authentication'))),
      body: AsyncView<bool>(
        value: ref.watch(_twoFactorStatusProvider),
        onRetry: () => ref.invalidate(_twoFactorStatusProvider),
        data: (enabled) => WriteBuilder(
          builder: (context, run) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                context.t(
                  enabled ? '2FA is on for this account.' : '2FA is off.',
                ),
              ),
              const SizedBox(height: 16),
              if (_recovery != null) ...[
                Text(context.t('Save these recovery codes:')),
                SelectableText(_recovery!.join('\n')),
                const SizedBox(height: 16),
              ],
              if (enabled)
                ..._enabledControls(context, run)
              else
                ..._setupControls(context, run),
            ],
          ),
        ),
      ),
    );
  }
}
