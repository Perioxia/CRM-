import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/team/team_providers.dart';

/// Active team picker. Shows nothing for roles that work on no team.
class TeamSwitcher extends ConsumerWidget {
  const TeamSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    if (user == null || user.isPlatformAdmin || user.isPurchase) {
      return const SizedBox.shrink();
    }
    return ref.watch(myTeamsProvider).when(
          skipLoadingOnRefresh: false,
          loading: () => const SizedBox.square(
            dimension: 48,
            child: Padding(
              padding: EdgeInsets.all(15),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          error: (error, _) => IconButton(
            icon: Icon(Icons.sync_problem, color: context.desk.error),
            tooltip:
                '${context.t('Could not load teams. Tap to retry.')} ${context.t(errorMessage(error))}',
            onPressed: () => ref.invalidate(myTeamsProvider),
          ),
          data: (mine) {
            if (mine.teams.isEmpty) {
              return Tooltip(
                message: context.t('Ask an admin to add you to a team'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    context.t('No team'),
                    style: TextStyle(
                        fontSize: 12, color: context.desk.textMuted),
                  ),
                ),
              );
            }
            return PopupMenuButton<int>(
              tooltip: context.t('Select team'),
              initialValue: mine.activeTeamId,
              onSelected: (id) {
                if (id != mine.activeTeamId) {
                  ref.read(myTeamsProvider.notifier).select(id);
                }
              },
              itemBuilder: (_) => [
                for (final team in mine.teams)
                  PopupMenuItem(value: team.id, child: Text(team.name)),
              ],
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(minHeight: 48, maxWidth: 160),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          mine.activeTeam?.name ?? context.t('Select team'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
            );
          },
        );
  }
}
