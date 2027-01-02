import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _stepOrder = [
  'sample_data',
  'import_csv',
  'invite_teammate',
  'connect_whatsapp',
  'connect_email',
  'create_form',
  'send_quote',
];

List<({String key, String label, bool done})> _sortedSteps(
  List<({String key, String label, bool done})> steps,
) {
  int rank(String key) {
    final i = _stepOrder.indexOf(key);
    return i == -1 ? _stepOrder.length : i;
  }

  final indexed = steps.indexed.toList()
    ..sort((a, b) {
      final byRank = rank(a.$2.key).compareTo(rank(b.$2.key));
      return byRank != 0 ? byRank : a.$1.compareTo(b.$1);
    });
  return [for (final entry in indexed) entry.$2];
}

/// The web's setup list on the sales, manager and MD dashboards. Hidden once
/// the company has finished or dismissed it.
class OnboardingChecklist extends ConsumerWidget {
  const OnboardingChecklist({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(onboardingProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              context.t(errorMessage(error)),
              style: TextStyle(color: context.desk.textSecondary),
            ),
            TextButton(
              onPressed: () => ref.invalidate(onboardingProvider),
              child: Text(context.t('Retry')),
            ),
          ],
        ),
        data: (status) => status.complete
            ? const SizedBox.shrink()
            : _card(context, ref, status),
      );

  Widget _card(BuildContext context, WidgetRef ref, Onboarding status) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('Get to your first claimed lead and WhatsApp reply'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            context.t('A short setup so nothing sits unread. Skip any time.'),
            style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
          ),
          for (final step in _sortedSteps(status.steps)) _Step(step: step),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: WriteBuilder(
              builder: (context, run) => TextButton(
                onPressed: run == null
                    ? null
                    : () => run(
                        () => ref
                            .read(insightsRepositoryProvider)
                            .dismissOnboarding(),
                        onSuccess: () => ref.invalidate(onboardingProvider),
                      ),
                child: Text(context.t('Dismiss')),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Step extends ConsumerWidget {
  const _Step({required this.step});

  final ({String key, String label, bool done}) step;

  /// The screen that completes [step], when this user can open one.
  String? _target(BuildContext context, AppRole? role) {
    final path = switch (step.key) {
      'import_csv' => '/leads',
      'invite_teammate' when role == AppRole.admin => '/admin-users',
      'connect_whatsapp' when role == AppRole.admin || role == AppRole.md =>
        '/settings/whatsapp',
      _ => null,
    };
    if (path == null || !canAccess(path, role)) return null;
    final match = GoRouter.of(context).configuration.findMatch(Uri.parse(path));
    return match.isError ? null : path;
  }

  Widget _row(BuildContext context, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: onTap == null ? 32 : 48),
      child: Row(
        children: [
          Icon(
            step.done ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 18,
            color: step.done ? context.desk.success : context.desk.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.t(step.label),
              style: TextStyle(
                color: onTap != null
                    ? context.desk.accent
                    : step.done
                    ? context.desk.textMuted
                    : context.desk.textPrimary,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (step.done) return _row(context, null);
    if (step.key == 'sample_data') {
      return WriteBuilder(
        builder: (context, run) => _row(
          context,
          run == null
              ? null
              : () {
                  final leads = ref.read(leadsRevisionProvider.notifier);
                  run(
                    () => ref.read(insightsRepositoryProvider).loadSampleData(),
                    success: 'Sample leads added',
                    onSuccess: () {
                      leads.bump();
                      ref.invalidate(onboardingProvider);
                    },
                  );
                },
        ),
      );
    }
    final target = _target(context, appRoleOf(ref.watch(authProvider).user));
    return _row(context, target == null ? null : () => context.push(target));
  }
}
