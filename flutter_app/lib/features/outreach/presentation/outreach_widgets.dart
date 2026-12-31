import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// A text field that reports each change, for forms whose button depends on it.
class Field extends StatelessWidget {
  const Field(
    this.controller,
    this.label, {
    super.key,
    this.onChanged,
    this.hint,
    this.lines = 1,
    this.secret = false,
    this.keyboard,
    this.code = false,
  });

  final TextEditingController controller;

  /// English source strings; translated here.
  final String label;
  final String? hint;
  final VoidCallback? onChanged;
  final int lines;
  final bool secret;
  final TextInputType? keyboard;

  /// True for ids, links and keys, which must not be autocorrected.
  final bool code;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      obscureText: secret,
      autocorrect: !secret && !code,
      enableSuggestions: !secret && !code,
      keyboardType: keyboard ?? (lines > 1 ? TextInputType.multiline : null),
      minLines: lines,
      maxLines: lines > 1 ? lines + 6 : 1,
      onChanged: (_) => onChanged?.call(),
      decoration: InputDecoration(
        labelText: context.t(label),
        hintText: hint == null ? null : context.t(hint!),
      ),
    ),
  );
}

/// A write whose success message depends on the server's answer.
Future<void> runWithNote(
  BuildContext context,
  WriteRunner run,
  Future<String> Function() write, {
  VoidCallback? onSuccess,
}) {
  final messenger = ScaffoldMessenger.of(context);
  var note = '';
  return run(
    () async => note = await write(),
    onSuccess: () {
      onSuccess?.call();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(note)));
    },
  );
}

/// The browser refused to open [url].
const cannotOpenBrowser = ApiException(message: 'Could not open the browser.');
