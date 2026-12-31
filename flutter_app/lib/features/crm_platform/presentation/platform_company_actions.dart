import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/crm_platform_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

void _reloadCompanies(WidgetRef ref, int id) {
  ref
    ..invalidate(crmPlatformPendingProvider)
    ..invalidate(crmPlatformCompaniesProvider)
    ..invalidate(crmPlatformMetricsProvider)
    ..invalidate(crmPlatformCompanyDetailProvider(id));
}

/// The decisions the web offers for a company in [status], each confirmed by
/// name.
class PlatformCompanyActions extends ConsumerWidget {
  const PlatformCompanyActions({
    super.key,
    required this.id,
    required this.name,
    required this.status,
  });

  final int id;
  final String name;
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(crmPlatformRepositoryProvider);
    final who = {'name': name};
    return WriteBuilder(
      builder: (context, run) {
        Future<void> confirmed({
          required String title,
          required String message,
          required String confirm,
          required Future<void> Function() write,
          required String done,
          bool destructive = false,
        }) async {
          final ok = await confirmAction(
            context,
            title: context.t(title),
            message: context.t(message, who),
            confirm: context.t(confirm),
            destructive: destructive,
          );
          if (!ok || !context.mounted) return;
          await run!(
            write,
            success: done,
            onSuccess: () => _reloadCompanies(ref, id),
          );
        }

        Widget primary(String label, VoidCallback onPressed) => FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: run == null ? null : onPressed,
          child: Text(context.t(label)),
        );
        Widget secondary(String label, VoidCallback onPressed) =>
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: run == null ? null : onPressed,
              child: Text(context.t(label)),
            );
        void activate(String label) => confirmed(
          title: 'Activate company?',
          message: '{name} becomes active and its users can use it.',
          confirm: label,
          done: 'Company activated',
          write: () => repo.setCompanyStatus(id, 'active'),
        );

        final buttons = switch (status) {
          'pending' => [
            primary(
              'Approve',
              () => confirmed(
                title: 'Approve company?',
                message: '{name} and its waiting users become active.',
                confirm: 'Approve',
                done: 'Company approved',
                write: () => repo.approveCompany(id),
              ),
            ),
            secondary('Reject', () async {
              final reason = await askWithNote(
                context,
                title: context.t('Reject company?'),
                message: context.t('Reject the signup of {name}?', who),
                confirm: context.t('Reject'),
                hint: context.t('Reason (optional)'),
                destructive: true,
              );
              if (reason == null || !context.mounted) return;
              await run!(
                () => repo.rejectCompany(id, reason: reason),
                success: 'Company rejected',
                onSuccess: () => _reloadCompanies(ref, id),
              );
            }),
          ],
          'active' => [
            secondary(
              'Suspend',
              () => confirmed(
                title: 'Suspend company?',
                message: 'Suspend {name}? Its users lose access.',
                confirm: 'Suspend',
                done: 'Company suspended',
                write: () => repo.setCompanyStatus(id, 'suspended'),
                destructive: true,
              ),
            ),
          ],
          'suspended' => [primary('Set active', () => activate('Set active'))],
          'rejected' => [
            secondary(
              'Reopen as pending',
              () => confirmed(
                title: 'Reopen as pending?',
                message: '{name} goes back to the pending signups.',
                confirm: 'Reopen as pending',
                done: 'Moved back to pending review',
                write: () => repo.setCompanyStatus(id, 'pending'),
              ),
            ),
            primary('Activate anyway', () => activate('Activate anyway')),
          ],
          _ => <Widget>[
            Muted(context.t('No actions available for this status.')),
          ],
        };
        return Wrap(spacing: 8, runSpacing: 8, children: buttons);
      },
    );
  }
}
