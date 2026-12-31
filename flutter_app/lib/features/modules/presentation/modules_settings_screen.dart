import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/module_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/modules/providers/module_providers.dart';
import 'package:perioxia_crm/features/settings/presentation/field_form.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class ModulesSettingsScreen extends ConsumerStatefulWidget {
  const ModulesSettingsScreen({super.key});

  @override
  ConsumerState<ModulesSettingsScreen> createState() =>
      _ModulesSettingsScreenState();
}

class _ModulesSettingsScreenState extends ConsumerState<ModulesSettingsScreen> {
  final _name = TextEditingController();
  final _slug = TextEditingController();
  int? _selected;

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    super.dispose();
  }

  ModuleRepository get _repo => ref.read(moduleRepositoryProvider);

  void _reload() {
    ref.invalidate(allModulesProvider);
    ref.invalidate(customModulesProvider);
  }

  Future<void> _delete(WriteRunner run, CustomModule module) async {
    final ok = await confirmAction(
      context,
      title: context.t('Delete module?'),
      message: context.t(
        'Delete {name} with its fields and records? This cannot be undone.',
        {'name': module.name},
      ),
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await run(
      () => _repo.delete(module.id),
      success: 'Module deleted',
      onSuccess: _reload,
    );
  }

  Widget _create() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _name,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: context.t('Module name'),
          hintText: 'Sites',
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _slug,
        autocorrect: false,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: context.t('Module slug'),
          hintText: 'sites',
        ),
      ),
      const SizedBox(height: 12),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed:
              run == null ||
                  _name.text.trim().isEmpty ||
                  _slug.text.trim().isEmpty
              ? null
              : () {
                  var id = 0;
                  run(
                    () async => id = await _repo.create(
                      _name.text.trim(),
                      _slug.text.trim(),
                    ),
                    success: 'Module created',
                    onSuccess: () {
                      _name.clear();
                      _slug.clear();
                      setState(() => _selected = id);
                      _reload();
                    },
                  );
                },
          child: Text(context.t('Create')),
        ),
      ),
    ],
  );

  Widget _module(CustomModule module, {required bool selected}) => AdminCard(
    key: ValueKey(module.id),
    onTap: () => setState(() => _selected = module.id),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${module.name}  /${module.slug}',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? context.desk.accent : null,
          ),
        ),
        if (!module.isActive) Muted(context.t('inactive')),
        WriteBuilder(
          builder: (context, run) => Wrap(
            spacing: 4,
            children: [
              if (module.isActive)
                TextButton(
                  onPressed: () => context.push('/modules/${module.slug}'),
                  child: Text(context.t('Open')),
                ),
              TextButton(
                onPressed: run == null
                    ? null
                    : () => run(
                        () => _repo.setActive(module.id, !module.isActive),
                        success: 'Saved',
                        onSuccess: _reload,
                      ),
                child: Text(
                  context.t(module.isActive ? 'Deactivate' : 'Activate'),
                ),
              ),
              IconButton(
                tooltip: context.t('Delete {name}', {'name': module.name}),
                icon: Icon(Icons.delete_outline, color: context.desk.error),
                onPressed: run == null ? null : () => _delete(run, module),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _fields(CustomModule module) => [
    SectionTitle(context.t('Fields on {name}', {'name': module.name})),
    InlineView<List<FieldDef>>(
      value: ref.watch(moduleFieldsProvider(module.id)),
      onRetry: () => ref.invalidate(moduleFieldsProvider(module.id)),
      data: (fields) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fields.isEmpty)
            Muted(context.t('No fields yet. Records still need a title.')),
          for (final field in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${field.name} (${field.key}, ${context.t(fieldTypes[field.type] ?? field.type)})',
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    FieldForm(
      key: ValueKey('new-field-${module.id}'),
      submitLabel: 'Add field',
      save: (body) async {
        await _repo.addField(module.id, body);
        ref.invalidate(moduleFieldsProvider(module.id));
      },
    ),
  ];

  @override
  Widget build(BuildContext context) => LoadedScreen<List<CustomModule>>(
    title: 'Custom modules',
    provider: allModulesProvider,
    children: (context, modules) {
      final selected =
          modules.where((m) => m.id == _selected).firstOrNull ??
          modules.firstOrNull;
      return [
        Text(
          context.t(
            'Company-defined objects with their own fields and records. Not extra fields on leads.',
          ),
        ),
        SectionTitle(context.t('New module')),
        _create(),
        SectionTitle(context.t('Modules')),
        if (modules.isEmpty) Muted(context.t('No modules yet.')),
        for (final module in modules)
          _module(module, selected: module.id == selected?.id),
        if (selected != null) ..._fields(selected),
      ];
    },
  );
}
