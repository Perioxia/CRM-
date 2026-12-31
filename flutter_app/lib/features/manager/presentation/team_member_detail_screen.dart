import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/manager/providers/manager_dashboard_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class TeamMemberDetailScreen extends ConsumerWidget {
  const TeamMemberDetailScreen({super.key, required this.userId});

  final int userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Team member'))),
      body: AsyncView<MemberPerformance>(
        value: ref.watch(managerMemberProvider(userId)),
        onRetry: () => ref.invalidate(managerMemberProvider(userId)),
        data: (member) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(member.name, style: Theme.of(context).textTheme.headlineSmall),
            Muted(member.email),
            SectionTitle(context.t('Leads')),
            InfoRow(context.t('Total'), '${member.leads}'),
            InfoRow(context.t('Converted'), '${member.converted}'),
            InfoRow(context.t('Lost'), '${member.lost}'),
            InfoRow(context.t('Win rate'), '${member.conversionRate}%'),
            SectionTitle(context.t('Orders')),
            InfoRow(context.t('Count'), '${member.orders}'),
            InfoRow(context.t('Total value'), formatInr(member.orderValue)),
            InfoRow(context.t('Paid'), formatInr(member.paidValue)),
            SectionTitle(context.t('Tasks')),
            InfoRow(context.t('Completed'), '${member.tasksCompleted}'),
            InfoRow(context.t('Pending'), '${member.tasksPending}'),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: () => context.push('/leads'),
              icon: const Icon(Icons.people_outline),
              label: Text(context.t('View team leads')),
            ),
          ],
        ),
      ),
    );
  }
}
