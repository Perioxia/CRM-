import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class LeadEditSheet extends StatefulWidget {
  const LeadEditSheet({super.key, required this.lead});

  final LeadDetail lead;

  @override
  State<LeadEditSheet> createState() => _LeadEditSheetState();
}

class _LeadEditSheetState extends State<LeadEditSheet> {
  late final _name = TextEditingController(text: widget.lead.name);
  late final _company = TextEditingController(text: widget.lead.company);
  late final _email = TextEditingController(text: widget.lead.email);
  late final _phone = TextEditingController(text: widget.lead.phone);

  @override
  void dispose() {
    for (final field in [_name, _company, _email, _phone]) {
      field.dispose();
    }
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, [
    TextInputType? keyboard,
  ]) => TextField(
    controller: controller,
    keyboardType: keyboard,
    decoration: InputDecoration(labelText: context.t(label)),
  );

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'Edit Lead',
    children: [
      _field(_name, 'Name *'),
      _field(_company, 'Company'),
      _field(_email, 'Email', TextInputType.emailAddress),
      _field(_phone, 'Phone', TextInputType.phone),
      WriteButton(
        label: 'Save Changes',
        success: 'Lead updated',
        write: () async {
          if (_name.text.trim().isEmpty) {
            throw const ApiException(message: 'Name is required');
          }
          await changeLead(
            context,
            widget.lead.id,
            (leads) => leads.updateLead(widget.lead.id, {
              'name': _name.text.trim(),
              'company': _company.text.trim(),
              'email': _email.text.trim(),
              'phone': _phone.text.trim(),
            }),
          );
        },
        onSuccess: () => Navigator.pop(context),
      ),
    ],
  );
}
