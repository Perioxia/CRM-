import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/account.dart';
import 'package:perioxia_crm/data/repositories/account_repository.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Creates an account, or edits [account].
class AccountFormPage extends ConsumerStatefulWidget {
  const AccountFormPage({super.key, this.account});

  final Account? account;

  @override
  ConsumerState<AccountFormPage> createState() => _AccountFormPageState();
}

class _AccountFormPageState extends ConsumerState<AccountFormPage> {
  final _form = GlobalKey<FormState>();

  Map<String, String?> get _saved => {
    'name': widget.account?.name,
    'website': widget.account?.website,
    'phone': widget.account?.phone,
    'gstin': widget.account?.gstin,
    'address': widget.account?.address,
  };

  late final _fields = {
    for (final field in _saved.entries)
      field.key: TextEditingController(text: field.value),
  };

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final repository = ref.read(accountRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    final values = {
      for (final field in _fields.entries)
        field.key: field.value.text.trim().isEmpty
            ? null
            : field.value.text.trim(),
    };
    final account = widget.account;
    if (account == null) {
      await repository.create(values..removeWhere((_, value) => value == null));
    } else {
      final saved = _saved;
      values.removeWhere((key, value) => value == saved[key]);
      if (values.isEmpty) return;
      await repository.update(account.id, values);
    }
    revision.bump();
  }

  Widget _field(
    String key,
    String label, {
    int maxLength = 255,
    int maxLines = 1,
    TextInputType? keyboard,
  }) => TextFormField(
    controller: _fields[key],
    maxLength: maxLength,
    maxLines: maxLines,
    keyboardType: keyboard,
    textCapitalization: key == 'gstin'
        ? TextCapitalization.characters
        : TextCapitalization.none,
    decoration: InputDecoration(labelText: context.t(label)),
    validator: key == 'name'
        ? (value) => (value ?? '').trim().isEmpty
              ? context.t('Name is required')
              : null
        : null,
  );

  @override
  Widget build(BuildContext context) {
    final editing = widget.account != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(editing ? 'Edit account' : 'Add account')),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              _field('name', 'Name *'),
              _field('website', 'Website', keyboard: TextInputType.url),
              _field(
                'phone',
                'Phone',
                maxLength: 50,
                keyboard: TextInputType.phone,
              ),
              _field('gstin', 'GSTIN', maxLength: 15),
              _field('address', 'Address', maxLength: 500, maxLines: 3),
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null
                      ? null
                      : () {
                          if (!_form.currentState!.validate()) return;
                          final navigator = Navigator.of(context);
                          run(
                            _save,
                            success: editing
                                ? 'Account saved'
                                : 'Account created',
                            onSuccess: navigator.pop,
                          );
                        },
                  child: Text(context.t('Save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
