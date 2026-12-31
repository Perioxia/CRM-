import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_settings_extras.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class AdminSettingsScreen extends ConsumerWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Company settings'))),
      body: AsyncView<CompanySettings>(
        value: ref.watch(companyAdminSettingsProvider),
        onRetry: () => ref.invalidate(companyAdminSettingsProvider),
        data: (settings) => _SettingsForm(settings: settings),
      ),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.settings});

  final CompanySettings settings;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  final _form = GlobalKey<FormState>();
  late final _text = {
    for (final entry in widget.settings.text.entries)
      entry.key: TextEditingController(text: entry.value),
  };
  late final _tax = TextEditingController(text: '${widget.settings.taxRate}');
  late final _validity = TextEditingController(
    text: '${widget.settings.quoteValidityDays}',
  );
  late bool _taskReminders = widget.settings.taskReminders;
  late bool _followupAlerts = widget.settings.followupAlerts;

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    _tax.dispose();
    _validity.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    int lines = 1,
    String? Function(String text)? validate,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      minLines: 1,
      maxLines: lines,
      onChanged: helper == null ? null : (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: context.t(label),
        helperText: helper,
        helperMaxLines: 3,
      ),
      validator: (value) {
        final message = validate?.call(value?.trim() ?? '');
        return message == null ? null : context.t(message);
      },
    ),
  );

  Map<String, dynamic> _body() => {
    for (final entry in _text.entries) entry.key: entry.value.text.trim(),
    'tax_rate': num.parse(_tax.text.trim()),
    'quote_validity_days': int.parse(_validity.text.trim()),
    'task_reminders_enabled': _taskReminders,
    'followup_alerts_enabled': _followupAlerts,
  };

  @override
  Widget build(BuildContext context) {
    const required = {'company_name', 'invoice_prefix'};
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final field in companyTextFields.entries)
              _field(
                _text[field.key]!,
                field.value,
                lines: field.key == 'address' ? 3 : 1,
                helper: field.key == 'invoice_prefix'
                    ? context.t(
                        'Invoices are numbered {prefix}-0001, {prefix}-0002, and so on.',
                        {'prefix': _text[field.key]!.text},
                      )
                    : null,
                validate: required.contains(field.key)
                    ? (text) => text.isEmpty ? 'Required' : null
                    : null,
              ),
            _field(
              _tax,
              'Default Tax Rate (%)',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              validate: (text) {
                final rate = num.tryParse(text);
                return rate == null || rate < 0 || rate > 100
                    ? 'Enter a number from 0 to 100'
                    : null;
              },
            ),
            _field(
              _validity,
              'Default quote validity (days)',
              keyboard: TextInputType.number,
              validate: (text) => (int.tryParse(text) ?? 0) < 1
                  ? 'Enter a whole number of 1 or more'
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('Task reminders')),
              value: _taskReminders,
              onChanged: (value) => setState(() => _taskReminders = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('Follow-up alerts')),
              value: _followupAlerts,
              onChanged: (value) => setState(() => _followupAlerts = value),
            ),
            const SizedBox(height: 8),
            WriteBuilder(
              builder: (context, run) => FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: run == null
                    ? null
                    : () {
                        if (!_form.currentState!.validate()) return;
                        run(
                          () => ref
                              .read(companyAdminRepositoryProvider)
                              .updateSettings(_body()),
                          success: 'Settings saved',
                          onSuccess: () =>
                              ref.invalidate(companyAdminSettingsProvider),
                        );
                      },
                child: Text(context.t('Save')),
              ),
            ),
            SectionTitle(context.t('Lead stages')),
            Text(widget.settings.leadStages.join(', ')),
            SectionTitle(context.t('Lost reasons')),
            Text(widget.settings.lostReasons.join(', ')),
            const SizedBox(height: 8),
            Muted(context.t('Lead stages and lost reasons are read-only.')),
            const AdminSettingsExtras(),
          ],
        ),
      ),
    );
  }
}
