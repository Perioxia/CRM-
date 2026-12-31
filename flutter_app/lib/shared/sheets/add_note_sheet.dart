import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class AddNoteSheet extends StatefulWidget {
  const AddNoteSheet({super.key, required this.save, required this.onAdded});

  final Future<void> Function(String content) save;
  final VoidCallback onAdded;

  @override
  State<AddNoteSheet> createState() => _AddNoteSheetState();
}

class _AddNoteSheetState extends State<AddNoteSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'Add Note',
    children: [
      TextField(
        controller: _note,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: context.t('Write your note...'),
          alignLabelWithHint: true,
        ),
      ),
      WriteButton(
        label: 'Save Note',
        success: 'Note saved',
        write: () async {
          final content = _note.text.trim();
          if (content.isEmpty) {
            throw const ApiException(message: 'Note cannot be empty');
          }
          await widget.save(content);
        },
        onSuccess: () {
          widget.onAdded();
          Navigator.pop(context);
        },
      ),
    ],
  );
}
