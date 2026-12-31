import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class SandboxScreen extends ConsumerWidget {
  const SandboxScreen({super.key});

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t('Create sandbox?'),
      message: context.t(
        'A copy of this company is made, with its own admin sign-in.',
      ),
      confirm: context.t('Create sandbox'),
    );
    if (!ok || !context.mounted) return;
    SandboxLogin? login;
    await run(
      () async =>
          login = await ref.read(settingsRepositoryProvider).createSandbox(),
      onSuccess: () {
        ref.invalidate(sandboxProvider);
        final copied = [
          for (final entry in login!.cloned.entries)
            if (entry.value > 0) '${entry.value} ${context.t(entry.key)}',
        ].join(', ');
        showSecret(
          context,
          title: context.t('Sandbox login'),
          values: {
            context.t('Email'): login!.email,
            context.t('Password'): login!.password,
          },
          note: [
            context.t(login!.hint),
            context.t('Copied {what}', {
              'what': copied.isEmpty ? context.t('no CRM rows') : copied,
            }),
          ].join('\n'),
        );
      },
    );
  }

  Future<void> _destroy(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    String name,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t('Destroy the sandbox?'),
      message: context.t(
        'Users of {name} will be disabled and you can create a new one later.',
        {'name': name},
      ),
      confirm: context.t('Destroy sandbox'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await run(
      () => ref.read(settingsRepositoryProvider).destroySandbox(),
      success: 'Sandbox destroyed',
      onSuccess: () => ref.invalidate(sandboxProvider),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      LoadedScreen<SandboxStatus>(
        title: 'Sandbox',
        provider: sandboxProvider,
        children: (context, status) {
          final sandbox = status.sandbox;
          return [
            Text(
              context.t(
                'An isolated copy of this company for experiments. Live records are copied (capped at 100 per type). Log in with the sandbox admin — live data stays untouched.',
              ),
            ),
            const SizedBox(height: 12),
            if (status.isSandbox)
              Text(
                status.parentName == null
                    ? context.t('You are currently inside a sandbox.')
                    : context.t(
                        'You are currently inside a sandbox (parent: {name}).',
                        {'name': status.parentName},
                      ),
                style: TextStyle(color: context.desk.warning),
              ),
            if (sandbox != null)
              AdminCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sandbox.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Muted(
                      [
                        context.t('Code {code}', {'code': sandbox.code}),
                        context.t(statusLabel(sandbox.status)),
                        ?sandbox.adminEmail,
                      ].join(' · '),
                    ),
                    const SizedBox(height: 8),
                    WriteBuilder(
                      builder: (context, run) => OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(64, 48),
                          foregroundColor: context.desk.error,
                        ),
                        onPressed: run == null
                            ? null
                            : () => _destroy(context, ref, run, sandbox.name),
                        child: Text(context.t('Destroy sandbox')),
                      ),
                    ),
                  ],
                ),
              )
            else if (!status.isSandbox)
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: tallButton,
                  onPressed: run == null
                      ? null
                      : () => _create(context, ref, run),
                  child: Text(context.t('Create sandbox')),
                ),
              ),
          ];
        },
      );
}
