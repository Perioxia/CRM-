import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/case_repository.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const caseStatusLabels = {
  'open': 'Open',
  'pending': 'Pending',
  'closed': 'Closed',
};

/// Opens a case, on [clientId] when given.
class CaseSheet extends ConsumerStatefulWidget {
  const CaseSheet({super.key, this.clientId});

  final int? clientId;

  @override
  ConsumerState<CaseSheet> createState() => _CaseSheetState();
}

class _CaseSheetState extends ConsumerState<CaseSheet> {
  final _subject = TextEditingController();
  final _body = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final subject = _subject.text.trim();
    final body = _body.text.trim();
    if (subject.isEmpty || body.isEmpty) {
      throw const ApiException(message: 'Enter a subject and the details.');
    }
    final container = ProviderScope.containerOf(context, listen: false);
    await container
        .read(caseRepositoryProvider)
        .create(subject: subject, body: body, clientId: widget.clientId);
    container.invalidate(casesProvider);
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'New case',
    children: [
      TextField(
        controller: _subject,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: context.t('Subject')),
      ),
      TextField(
        controller: _body,
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: context.t('Details')),
      ),
      WriteButton(
        label: 'Open case',
        success: 'Case opened',
        write: _create,
        onSuccess: () => Navigator.pop(context),
      ),
    ],
  );
}
