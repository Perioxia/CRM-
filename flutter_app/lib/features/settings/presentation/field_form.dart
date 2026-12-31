import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const fieldTypes = {
  'text': 'Text',
  'number': 'Number',
  'date': 'Date',
  'picklist': 'Picklist',
};

/// Name, key, type and picklist options of a new field.
class FieldForm extends StatefulWidget {
  const FieldForm({super.key, required this.submitLabel, required this.save});

  /// English source string.
  final String submitLabel;

  /// Sends the field; [body] has `name`, `field_key`, `field_type` and, for a
  /// picklist, `options`.
  final Future<void> Function(Map<String, dynamic> body) save;

  @override
  State<FieldForm> createState() => _FieldFormState();
}

class _FieldFormState extends State<FieldForm> {
  final _name = TextEditingController();
  final _key = TextEditingController();
  final _options = TextEditingController();
  String _type = 'text';

  @override
  void dispose() {
    _name.dispose();
    _key.dispose();
    _options.dispose();
    super.dispose();
  }

  List<String> get _choices => [
    for (final option in _options.text.split(','))
      if (option.trim().isNotEmpty) option.trim(),
  ];

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      _key.text.trim().isNotEmpty &&
      (_type != 'picklist' || _choices.isNotEmpty);

  Widget _input(
    TextEditingController controller,
    String label, {
    String? hint,
    bool code = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      autocorrect: !code,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: context.t(label), hintText: hint),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _input(_name, 'Field name'),
      _input(_key, 'Field key', hint: 'key_slug', code: true),
      Picker<String>(
        label: 'Field type',
        value: _type,
        options: fieldTypes,
        onChanged: (value) => setState(() => _type = value),
      ),
      const SizedBox(height: 12),
      if (_type == 'picklist') _input(_options, 'Options, comma separated'),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null || !_ready
              ? null
              : () => run(
                  () => widget.save({
                    'name': _name.text.trim(),
                    'field_key': _key.text.trim(),
                    'field_type': _type,
                    if (_type == 'picklist') 'options': _choices,
                  }),
                  success: 'Field added',
                  onSuccess: () {
                    _name.clear();
                    _key.clear();
                    _options.clear();
                    setState(() {});
                  },
                ),
          child: Text(context.t(widget.submitLabel)),
        ),
      ),
    ],
  );
}
