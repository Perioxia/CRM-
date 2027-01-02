import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';
import 'package:perioxia_crm/features/auth/presentation/recovery_codes.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

typedef _Status = ({bool enabled, int codesLeft, String? confirmedAt});

final _twoFactorStatusProvider = FutureProvider.autoDispose<_Status>((
  ref,
) async {
  final json = await ref.watch(authRepositoryProvider).twoFactorStatus();
  return (
    enabled: json['enabled'] as bool,
    codesLeft: json['recovery_codes_remaining'] as int,
    confirmedAt: json['confirmed_at'] as String?,
  );
});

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

  Future<void> _regenerate(WriteRunner run) async {
    final ok = await confirmAction(
      context,
      title: context.t('Regenerate recovery codes?'),
      message: context.t(
        'Your existing codes stop working and 10 new ones are issued.',
      ),
      confirm: context.t('Regenerate'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    var codes = <String>[];
    await run(
      () async => codes = await ref
          .read(authRepositoryProvider)
          .twoFactorRegenerate(_password.text),
      onSuccess: () {
        _password.clear();
        setState(() => _recovery = codes);
        ref.invalidate(_twoFactorStatusProvider);
      },
    );
  }

  List<Widget> _enabledControls(BuildContext context, WriteRunner? run) => [
    TextField(
      controller: _password,
      obscureText: true,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: context.t('Confirm your password'),
      ),
    ),
    const SizedBox(height: 12),
    OutlinedButton.icon(
      style: tallButton,
      onPressed: run == null || _password.text.isEmpty
          ? null
          : () => _regenerate(run),
      icon: const Icon(Icons.key_outlined),
      label: Text(context.t('Regenerate recovery codes')),
    ),
    const SizedBox(height: 8),
    OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        foregroundColor: context.desk.error,
      ),
      onPressed: run == null || _password.text.isEmpty
          ? null
          : () => _disable(run),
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
      OpenAuthenticatorButton(setup.uri),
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
      body: AsyncView<_Status>(
        value: ref.watch(_twoFactorStatusProvider),
        onRetry: () => ref.invalidate(_twoFactorStatusProvider),
        data: (status) => WriteBuilder(
          builder: (context, run) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                context.t(
                  status.enabled
                      ? '2FA is on for this account.'
                      : '2FA is off.',
                ),
              ),
              if (status.enabled && (status.confirmedAt ?? '').isNotEmpty)
                Muted(
                  context.t('Enabled on {date}', {
                    'date': formatDateTime(status.confirmedAt),
                  }),
                ),
              if (status.enabled)
                Muted(
                  context.t('{count} recovery code(s) remaining.', {
                    'count': status.codesLeft,
                  }),
                ),
              const SizedBox(height: 16),
              if (_recovery != null)
                RecoveryCodes(
                  codes: _recovery!,
                  doneLabel: context.t("I've saved these codes"),
                  onDone: () => setState(() => _recovery = null),
                )
              else if (status.enabled)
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
