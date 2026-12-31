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

class WebhooksScreen extends StatelessWidget {
  const WebhooksScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<List<WebhookEndpoint>>(
    title: 'Outbound webhooks',
    provider: webhooksProvider,
    children: (context, endpoints) => [
      Text(
        context.t(
          'POST signed JSON for lead.created, deal.stage_changed, and invoice.paid.',
        ),
      ),
      const SizedBox(height: 12),
      const _AddEndpoint(),
      SectionTitle(context.t('Endpoints')),
      if (endpoints.isEmpty) Muted(context.t('No endpoints yet')),
      for (final endpoint in endpoints)
        _Endpoint(key: ValueKey(endpoint.id), endpoint: endpoint),
    ],
  );
}

class _AddEndpoint extends ConsumerStatefulWidget {
  const _AddEndpoint();

  @override
  ConsumerState<_AddEndpoint> createState() => _AddEndpointState();
}

class _AddEndpointState extends ConsumerState<_AddEndpoint> {
  final _url = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _add(WriteRunner run) async {
    final url = _url.text.trim();
    final ok = await confirmAction(
      context,
      title: context.t('Add endpoint?'),
      message: context.t('CRM events will be sent to {url}.', {'url': url}),
      confirm: context.t('Add endpoint'),
    );
    if (!ok || !mounted) return;
    var secret = '';
    await run(
      () async => secret = await ref
          .read(settingsRepositoryProvider)
          .createWebhook(url),
      onSuccess: () {
        _url.clear();
        ref.invalidate(webhooksProvider);
        showSecret(
          context,
          title: context.t('Copy this signing secret now'),
          values: {context.t('Signing secret'): secret},
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _url,
        keyboardType: TextInputType.url,
        autocorrect: false,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: context.t('HTTPS endpoint'),
          hintText: 'https://example.com/hooks/perioxia',
        ),
      ),
      const SizedBox(height: 12),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null || _url.text.trim().isEmpty
              ? null
              : () => _add(run),
          child: Text(context.t('Add endpoint')),
        ),
      ),
    ],
  );
}

class _Endpoint extends ConsumerWidget {
  const _Endpoint({super.key, required this.endpoint});

  final WebhookEndpoint endpoint;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(endpoint.url),
              Muted(endpoint.events?.join(', ') ?? context.t('all events')),
            ],
          ),
        ),
        WriteBuilder(
          builder: (context, run) => IconButton(
            tooltip: context.t('Delete endpoint'),
            icon: Icon(Icons.delete_outline, color: context.desk.error),
            onPressed: run == null
                ? null
                : () async {
                    final ok = await confirmAction(
                      context,
                      title: context.t('Remove this endpoint?'),
                      message: endpoint.url,
                      confirm: context.t('Remove'),
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    await run(
                      () => ref
                          .read(settingsRepositoryProvider)
                          .deleteWebhook(endpoint.id),
                      success: 'Endpoint removed',
                      onSuccess: () => ref.invalidate(webhooksProvider),
                    );
                  },
          ),
        ),
      ],
    ),
  );
}
