import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The parts of the web's company settings that save on their own: reminders,
/// the 2FA requirement, custom fields and the personal notification choices.
class AdminSettingsExtras extends ConsumerWidget {
  const AdminSettingsExtras({super.key});

  Future<void> _remind(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t('Send due reminders now?'),
      message: context.t(
        'Assignees with due tasks and follow-ups are emailed.',
      ),
      confirm: context.t('Send'),
    );
    if (!ok || !context.mounted) return;
    ({int tasks, int followUps})? sent;
    await run(
      () async =>
          sent = await ref.read(settingsRepositoryProvider).runReminders(),
      onSuccess: () => showNote(
        context,
        context.t('Sent {tasks} task and {followUps} follow-up reminder(s).', {
          'tasks': sent!.tasks,
          'followUps': sent!.followUps,
        }),
      ),
    );
  }

  Future<void> _require2fa(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    bool required,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t(required ? 'Require 2FA?' : 'Stop requiring 2FA?'),
      message: context.t(
        required
            ? 'Every member must set up two-factor authentication to sign in.'
            : 'Members can sign in with a password alone.',
      ),
      confirm: context.t(required ? 'Require 2FA' : 'Stop requiring'),
      destructive: !required,
    );
    if (!ok || !context.mounted) return;
    await run(
      () => ref.read(settingsRepositoryProvider).setRequire2fa(required),
      success: 'Saved',
      onSuccess: () => ref.invalidate(require2faProvider),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(context.t('Reminders')),
      WriteBuilder(
        builder: (context, run) => OutlinedButton(
          style: tallButton,
          onPressed: run == null ? null : () => _remind(context, ref, run),
          child: Text(context.t('Send due reminders now')),
        ),
      ),
      const SizedBox(height: 4),
      Muted(
        context.t(
          'Emails go to the assignee when SMTP is configured. WhatsApp is not sent yet.',
        ),
      ),
      SectionTitle(context.t('Security')),
      InlineView<bool>(
        value: ref.watch(require2faProvider),
        onRetry: () => ref.invalidate(require2faProvider),
        data: (required) => WriteBuilder(
          builder: (context, run) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('Require 2FA for all members')),
            value: required,
            onChanged: run == null
                ? null
                : (value) => _require2fa(context, ref, run, value),
          ),
        ),
      ),
      for (final (icon, label, path) in const [
        (
          Icons.list_alt_outlined,
          'Custom fields',
          '/admin-settings/custom-fields',
        ),
        (
          Icons.notifications_active_outlined,
          'Notification categories',
          '/settings/notification-preferences',
        ),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(context.t(label)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(path),
        ),
    ],
  );
}
