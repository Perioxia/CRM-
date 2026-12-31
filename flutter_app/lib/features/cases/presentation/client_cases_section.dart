import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/case_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/cases/presentation/case_widgets.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// The cases of one client, with a button to open another.
class ClientCasesSection extends StatelessWidget {
  const ClientCasesSection({super.key, required this.clientId});

  final int clientId;

  @override
  Widget build(BuildContext context) => ExpandCard(
    title: 'Cases',
    child: Consumer(
      builder: (context, ref, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: () => showSheet(context, CaseSheet(clientId: clientId)),
            icon: const Icon(Icons.support_agent),
            label: Text(context.t('Open case')),
          ),
          AsyncView<List<SupportCase>>(
            value: ref.watch(casesProvider(clientId)),
            onRetry: () => ref.invalidate(casesProvider(clientId)),
            data: (rows) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: MutedText(context.t('No cases on this client.')),
                  ),
                for (final row in rows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row.subject),
                    subtitle: Text(
                      context.t(caseStatusLabels[row.status] ?? row.status),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
