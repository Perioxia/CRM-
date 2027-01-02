import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/models/client.dart';
import 'package:perioxia_crm/features/privacy/privacy_section.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_form_screen.dart';
import 'package:perioxia_crm/features/documents/presentation/documents_section.dart';
import 'package:perioxia_crm/features/cases/presentation/client_cases_section.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/data/repositories/client_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/activity_panels.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/clients/presentation/client_fields.dart';
import 'package:perioxia_crm/features/clients/providers/clients_provider.dart';
import 'package:perioxia_crm/features/custom_fields/custom_values_section.dart';
import 'package:perioxia_crm/features/softphone/softphone_call_button.dart';
import 'package:perioxia_crm/shared/sheets/add_note_sheet.dart';
import 'package:perioxia_crm/shared/sheets/create_task_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

void reloadClient(ProviderContainer container, int clientId) {
  container.invalidate(clientDetailProvider(clientId));
  container.invalidate(clientChurnProvider(clientId));
  container.read(activityRevisionProvider.notifier).bump();
}

class ClientDetailScreen extends ConsumerWidget {
  const ClientDetailScreen({super.key, required this.clientId});

  final int clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(clientDetailProvider(clientId));
    final role = appRoleOf(ref.watch(authProvider).user);
    // As on the web page, a manager reads a client but does not change it.
    final canChange = role == AppRole.sales || role == AppRole.md;
    final loaded = value.whenOrNull(data: (_) => true) ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Client Details')),
        actions: [
          if (canChange && loaded) ...[
            IconButton(
              tooltip: context.t('Add Task'),
              icon: const Icon(Icons.add_task),
              onPressed: () => _addTask(context),
            ),
            IconButton(
              tooltip: context.t('Add Note'),
              icon: const Icon(Icons.note_add_outlined),
              onPressed: () => _addNote(context),
            ),
          ],
        ],
      ),
      body: AsyncView<ClientDetail>(
        value: value,
        onRetry: () => ref.invalidate(clientDetailProvider(clientId)),
        data: (client) =>
            _ClientBody(client: client, role: role, canChange: canChange),
      ),
    );
  }

  Future<void> _addTask(BuildContext context) {
    final container = ProviderScope.containerOf(context, listen: false);
    return showSheet(
      context,
      CreateTaskSheet(
        clientId: clientId,
        onCreated: () => reloadClient(container, clientId),
      ),
    );
  }

  Future<void> _addNote(BuildContext context) {
    final container = ProviderScope.containerOf(context, listen: false);
    return showSheet(
      context,
      AddNoteSheet(
        save: (content) =>
            container.read(clientRepositoryProvider).addNote(clientId, content),
        onAdded: () => reloadClient(container, clientId),
      ),
    );
  }
}

class _ClientBody extends ConsumerWidget {
  const _ClientBody({
    required this.client,
    required this.role,
    required this.canChange,
  });

  final ClientDetail client;
  final AppRole? role;
  final bool canChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parent = ActivityParent.client(client.id);
    final container = ProviderScope.containerOf(context, listen: false);
    return RefreshIndicator(
      onRefresh: () async => reloadClient(
        ProviderScope.containerOf(context, listen: false),
        client.id,
      ),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Text(client.name, style: Theme.of(context).textTheme.headlineSmall),
          if (client.company != null && client.company!.isNotEmpty)
            MutedText(client.company!),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(label: 'Active', color: context.desk.success),
          ),
          ChurnLine(clientId: client.id),
          const SizedBox(height: 8),
          if (canChange) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => _createOrder(context),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(context.t('Create Order')),
                ),
                if (role == AppRole.sales)
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.push('/quotes/new?client_id=${client.id}'),
                    icon: const Icon(Icons.request_quote_outlined),
                    label: Text(context.t('Quotation')),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          SectionCard(
            title: 'Contact Information',
            child: Column(
              children: [
                InfoRow(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: client.email,
                ),
                InfoRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: client.phone,
                ),
                InfoRow(
                  icon: Icons.place_outlined,
                  label: 'Address',
                  value: client.address,
                ),
                InfoRow(
                  icon: Icons.person_outline,
                  label: 'Account Owner',
                  value: client.assignedToName,
                ),
                InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Since',
                  value: formatDate(client.createdAt),
                ),
                InfoRow(
                  icon: Icons.tag,
                  label: 'Internal Ref',
                  value: 'CLI-${client.id}',
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'Additional Details',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GstinField(
                  key: ValueKey(client.gstin),
                  client: client,
                  canEdit: canChange,
                ),
                const SizedBox(height: 12),
                AccountField(client: client, canEdit: canChange),
              ],
            ),
          ),
          CustomValuesSection(
            entity: 'client',
            values: client.customFields,
            canEdit: canChange,
            save: (context, values) async {
              final container = ProviderScope.containerOf(
                context,
                listen: false,
              );
              await container.read(clientRepositoryProvider).updateClient(
                client.id,
                {'custom_fields': values},
              );
              reloadClient(container, client.id);
            },
          ),
          _tasks(context),
          _invoices(context),
          _notes(context),
          DocumentsSection(owner: (type: 'client', id: client.id)),
          SoftphoneCallButton(
            clientId: client.id,
            toPhone: client.phone,
            label: client.name,
            onPlaced: () => reloadClient(container, client.id),
          ),
          CallsPanel(parent: parent, canLog: true),
          MeetingsPanel(parent: parent, canSchedule: true),
          EmailPanel(parent: parent, toEmail: client.email),
          ClientCasesSection(clientId: client.id),
          TimelinePanel(parent: parent),
          if (canHandlePersonalData(role))
            PrivacySection(
              kind: 'clients',
              id: client.id,
              name: client.name,
              onErased: () => reloadClient(
                ProviderScope.containerOf(context, listen: false),
                client.id,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _createOrder(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final id = await InvoiceFormScreen.open(
      context,
      client: ClientOption(
        id: client.id,
        name: client.name,
        company: client.company,
      ),
    );
    if (id == null) return;
    reloadClient(container, client.id);
  }

  Widget _tasks(BuildContext context) => SectionCard(
    title: 'Tasks',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (client.tasks.isEmpty)
          MutedText(context.t('No tasks found for this client.'))
        else
          MutedText(
            context.t('{count} Open', {
              'count': client.tasks.where((task) => !task.isCompleted).length,
            }),
          ),
        for (final task in client.tasks)
          InkWell(
            onTap: canAccess('/tasks', role)
                ? () => context.push('/tasks')
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    task.isCompleted
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    size: 18,
                    color: task.isCompleted
                        ? context.desk.success
                        : context.desk.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(task.title),
                        MutedText(
                          [
                            if (task.due != null) context.t(task.due!),
                            if (task.priority != null)
                              context.t(task.priority!),
                            context.t(task.status),
                          ].join(' · '),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _invoices(BuildContext context) => SectionCard(
    title: 'Orders & Invoices',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            if (canAccess('/orders', role) && client.invoices.isNotEmpty)
              TextButton(
                onPressed: () => context.push(
                  Uri(
                    path: '/orders',
                    queryParameters: {
                      'clientId': '${client.id}',
                      'clientName': client.name,
                    },
                  ).toString(),
                ),
                child: Text(context.t('View orders')),
              ),
            if (canAccess('/md-invoices', role) && client.invoices.isNotEmpty)
              TextButton(
                onPressed: () => context.push(
                  Uri(
                    path: '/md-invoices',
                    queryParameters: {'search': client.name},
                  ).toString(),
                ),
                child: Text(context.t('View all')),
              ),
          ],
        ),
        if (client.invoices.isEmpty)
          MutedText(context.t('No transaction history found.'))
        else
          MutedText(
            context.t('{count} Total', {'count': client.invoices.length}),
          ),
        for (final invoice in client.invoices)
          InkWell(
            onTap: () => context.push('/invoices/${invoice.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          invoice.number ?? '#${invoice.id}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      Text(formatInr(invoice.total)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (invoice.status != null)
                        StatusBadge(label: invoice.status!),
                      MutedText(
                        '${context.t('Issued Date')}: ${formatDate(invoice.issuedDate)}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _notes(BuildContext context) => SectionCard(
    title: 'Notes',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (client.notes.isEmpty) MutedText(context.t('No notes yet.')),
        for (final note in client.notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(note.content),
                MutedText(
                  '${note.author ?? context.t('System')} · ${formatDate(note.date)}',
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
