import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

typedef _Preferences = ({List<String> available, Set<String> muted});

/// Read here rather than in `build`, so a response that lost a list shows the
/// error state.
final _notificationPrefsProvider = FutureProvider.autoDispose<_Preferences>((
  ref,
) async {
  final api = ref.watch(apiClientProvider);
  final response = await api.get(ApiEndpoints.notificationPreferences);
  final json = jsonObject(response.data);
  return (
    available: List<String>.from(json['available_categories'] as List),
    muted: Set<String>.from(json['muted_categories'] as List),
  );
});

const _descriptions = {
  'general': 'Core account and system notices.',
  'tasks': 'Assignments, due updates, and completions.',
  'leads': 'Lead assignment and status changes.',
  'inventory': 'Low-stock and stock movement alerts.',
  'finance': 'Invoice and ledger-related notifications.',
  'leave': 'Leave request and approval updates.',
  'approvals': 'User/team transfer and approval workflows.',
  'admin': 'Administrative and platform governance notices.',
  'ai': 'Assistant activity and execution updates.',
};

class NotificationPreferencesScreen extends ConsumerWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Notification categories'))),
      body: AsyncView<_Preferences>(
        value: ref.watch(_notificationPrefsProvider),
        onRetry: () => ref.invalidate(_notificationPrefsProvider),
        data: (preferences) {
          final (:available, :muted) = preferences;
          return RefreshIndicator(
            onRefresh: () => ref.refresh(_notificationPrefsProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  context.t(
                    'Turn off categories you do not want in your notification feed. “General” cannot be muted.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: context.desk.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                if (available.contains('general'))
                  ListTile(
                    title: Text(context.t(_label('general'))),
                    subtitle: Text(context.t(_descriptions['general']!)),
                    trailing: Text(context.t('Required')),
                  ),
                for (final category in available.where((c) => c != 'general'))
                  WriteBuilder(
                    builder: (context, run) {
                      final isMuted = muted.contains(category);
                      return SwitchListTile(
                        title: Text(context.t(_label(category))),
                        subtitle: Text(
                          context.t(
                            _descriptions[category] ?? 'Notification category',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.desk.textSecondary,
                          ),
                        ),
                        value: !isMuted,
                        onChanged: run == null
                            ? null
                            : (enabled) => run(() async {
                                final next = {...muted};
                                enabled
                                    ? next.remove(category)
                                    : next.add(category);
                                await ref
                                    .read(apiClientProvider)
                                    .put(
                                      ApiEndpoints.notificationPreferences,
                                      data: {'muted_categories': next.toList()},
                                    );
                                ref.invalidate(_notificationPrefsProvider);
                              }),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _label(String category) =>
      category[0].toUpperCase() + category.substring(1);
}
