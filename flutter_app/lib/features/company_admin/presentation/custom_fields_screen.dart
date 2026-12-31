import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/field_form.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';

const _entities = {'lead': 'Lead', 'deal': 'Deal', 'client': 'Client'};

class CustomFieldsScreen extends ConsumerStatefulWidget {
  const CustomFieldsScreen({super.key});

  @override
  ConsumerState<CustomFieldsScreen> createState() => _CustomFieldsScreenState();
}

class _CustomFieldsScreenState extends ConsumerState<CustomFieldsScreen> {
  String _entity = 'lead';

  @override
  Widget build(BuildContext context) => LoadedScreen<List<FieldDef>>(
    title: 'Custom fields',
    provider: customFieldsProvider,
    children: (context, fields) => [
      Text(
        context.t(
          'Shown on leads, deals, and clients. Keys cannot be changed later.',
        ),
      ),
      SectionTitle(context.t('New field')),
      Picker<String>(
        label: 'Used on',
        value: _entity,
        options: _entities,
        onChanged: (value) => setState(() => _entity = value),
      ),
      const SizedBox(height: 12),
      FieldForm(
        submitLabel: 'Add',
        save: (body) async {
          await ref.read(settingsRepositoryProvider).createCustomField({
            'entity_type': _entity,
            ...body,
          });
          ref.invalidate(customFieldsProvider);
        },
      ),
      SectionTitle(context.t('Fields')),
      if (fields.isEmpty) Muted(context.t('No custom fields yet.')),
      for (final field in fields)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                field.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Muted(
                [
                  context.t(_entities[field.entityType] ?? field.entityType!),
                  field.key,
                  context.t(fieldTypes[field.type] ?? field.type),
                  if (!field.isActive) context.t('inactive'),
                ].join(' · '),
              ),
            ],
          ),
        ),
    ],
  );
}
