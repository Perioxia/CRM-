import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class WhatsAppSettingsScreen extends StatelessWidget {
  const WhatsAppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<WhatsAppSetup>(
    title: 'WhatsApp templates',
    provider: whatsAppSetupProvider,
    children: (context, setup) => [
      Muted(
        '${context.t('Gupshup approved templates only.')} ${context.t(setup.connection.configured ? 'Connection is ready.' : 'Connection is not configured.')}',
      ),
      const SizedBox(height: 8),
      CopyRow(
        context.t('Point Gupshup’s inbound webhook at'),
        '${AppConstants.apiBaseUrl}/api/whatsapp/webhook?source=${setup.connection.source ?? 'YOUR_NUMBER'}',
      ),
      SectionTitle(context.t('Gupshup connection')),
      _ConnectionForm(setup: setup),
      SectionTitle(context.t('Add template')),
      const _TemplateForm(),
      SectionTitle(context.t('Templates')),
      if (setup.templates.isEmpty) Muted(context.t('No templates yet.')),
      for (final template in setup.templates)
        _Template(key: ValueKey(template.id), template: template),
    ],
  );
}

class _ConnectionForm extends ConsumerStatefulWidget {
  const _ConnectionForm({required this.setup});

  final WhatsAppSetup setup;

  @override
  ConsumerState<_ConnectionForm> createState() => _ConnectionFormState();
}

class _ConnectionFormState extends ConsumerState<_ConnectionForm> {
  final _source = TextEditingController();
  final _key = TextEditingController();

  /// 0 keeps SMS for day 1.
  int _cadence = 0;

  @override
  void initState() {
    super.initState();
    _fill(widget.setup.connection);
  }

  @override
  void didUpdateWidget(_ConnectionForm old) {
    super.didUpdateWidget(old);
    if (old.setup.connection != widget.setup.connection) {
      _fill(widget.setup.connection);
    }
  }

  @override
  void dispose() {
    _source.dispose();
    _key.dispose();
    super.dispose();
  }

  void _fill(WhatsAppConnection connection) {
    _source.text = connection.source ?? '';
    _cadence = connection.cadenceTemplateId ?? 0;
  }

  Future<void> _save(WriteRunner run) async {
    final yes = await confirmAction(
      context,
      title: context.t('Save WhatsApp connection?'),
      message: context.t(
        'Company WhatsApp messages will be sent from {number}.',
        {'number': _source.text.trim()},
      ),
      confirm: context.t('Save connection'),
    );
    if (!yes || !mounted) return;
    final key = _key.text.trim();
    await run(() async {
      final saved = await ref
          .read(outreachRepositoryProvider)
          .saveWhatsAppConnection({
            'source': _source.text.trim(),
            'cadence_template_id': _cadence == 0 ? null : _cadence,
            if (key.isNotEmpty) 'api_key': key,
          });
      if (mounted) setState(() => _fill(saved));
      _key.clear();
      ref.invalidate(whatsAppSetupProvider);
    }, success: 'Connection saved');
  }

  @override
  Widget build(BuildContext context) {
    final options = {
      0: context.t('Keep SMS for day 1'),
      for (final template in widget.setup.templates) template.id: template.name,
    };
    options.putIfAbsent(_cadence, () => '#$_cadence');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(
          _source,
          'Source WhatsApp number',
          hint: '917834811114',
          keyboard: TextInputType.phone,
        ),
        Field(
          _key,
          'API key',
          hint: widget.setup.connection.configured
              ? 'Leave blank to keep current'
              : null,
          secret: true,
        ),
        Picker<int>(
          label: 'Cadence day-1 template (optional)',
          value: _cadence,
          options: options,
          translate: false,
          onChanged: (value) => setState(() => _cadence = value),
        ),
        const SizedBox(height: 12),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            style: tallButton,
            onPressed: run == null ? null : () => _save(run),
            child: Text(context.t('Save connection')),
          ),
        ),
      ],
    );
  }
}

class _TemplateForm extends ConsumerStatefulWidget {
  const _TemplateForm();

  @override
  ConsumerState<_TemplateForm> createState() => _TemplateFormState();
}

class _TemplateFormState extends ConsumerState<_TemplateForm> {
  final _name = TextEditingController();
  final _providerId = TextEditingController();
  final _keys = TextEditingController(text: 'name');

  @override
  void dispose() {
    _name.dispose();
    _providerId.dispose();
    _keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Field(_name, 'Internal name', onChanged: () => setState(() {})),
      Field(
        _providerId,
        'Gupshup template id',
        onChanged: () => setState(() {}),
        code: true,
      ),
      Field(
        _keys,
        'Variable keys, comma-separated (name, company)',
        code: true,
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed:
              run == null ||
                  _name.text.trim().isEmpty ||
                  _providerId.text.trim().isEmpty
              ? null
              : () => run(
                  () => ref
                      .read(outreachRepositoryProvider)
                      .createWhatsAppTemplate({
                        'name': _name.text.trim(),
                        'provider_template_id': _providerId.text.trim(),
                        'language': 'en',
                        'variable_keys': [
                          for (final key in _keys.text.split(','))
                            if (key.trim().isNotEmpty) key.trim(),
                        ],
                      }),
                  success: 'Template saved',
                  onSuccess: () {
                    _name.clear();
                    _providerId.clear();
                    setState(() {});
                    ref.invalidate(whatsAppSetupProvider);
                  },
                ),
          child: Text(context.t('Save template')),
        ),
      ),
    ],
  );
}

class _Template extends ConsumerWidget {
  const _Template({super.key, required this.template});

  final WhatsAppProviderTemplate template;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(template.name), Muted(template.providerTemplateId)],
          ),
        ),
        WriteBuilder(
          builder: (context, run) => IconButton(
            tooltip: context.t('Delete {what}', {'what': template.name}),
            icon: Icon(Icons.delete_outline, color: context.desk.error),
            onPressed: run == null
                ? null
                : () async {
                    final yes = await confirmAction(
                      context,
                      title: context.t('Delete template?'),
                      message: template.name,
                      confirm: context.t('Delete'),
                      destructive: true,
                    );
                    if (!yes || !context.mounted) return;
                    await run(
                      () => ref
                          .read(outreachRepositoryProvider)
                          .deleteWhatsAppTemplate(template.id),
                      success: 'Template deleted',
                      onSuccess: () => ref.invalidate(whatsAppSetupProvider),
                    );
                  },
          ),
        ),
      ],
    ),
  );
}
