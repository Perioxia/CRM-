import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

/// Runs a write and reports the outcome. Returns true when it succeeded.
/// Errors raised inside a sheet or dialog open their own dialog, because a
/// snack bar would be hidden behind it.
Future<bool> runWrite(
  BuildContext context,
  Future<void> Function() write, {
  String? success,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final overModal = ModalRoute.of(context) is PopupRoute;
  final successText = success == null ? null : context.t(success);
  final ok = context.t('OK');
  String translated(String message) =>
      context.mounted ? context.t(message) : message;

  try {
    await write();
  } catch (error) {
    final message = translated(errorMessage(error));
    if (overModal && navigator.mounted) {
      unawaited(
        showDialog<void>(
          context: navigator.context,
          builder: (dialog) => AlertDialog(
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(ok),
              ),
            ],
          ),
        ),
      );
    } else if (messenger.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
    return false;
  }
  if (successText != null && messenger.mounted) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(successText)));
  }
  return true;
}

/// Starts a write through [runWrite]; null while one is already running.
typedef WriteRunner = Future<void> Function(
  Future<void> Function() write, {
  String? success,
  VoidCallback? onSuccess,
});

/// Disables whatever it builds while its write is in flight.
class WriteBuilder extends StatefulWidget {
  const WriteBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, WriteRunner? run) builder;

  @override
  State<WriteBuilder> createState() => _WriteBuilderState();
}

class _WriteBuilderState extends State<WriteBuilder> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function() write, {
    String? success,
    VoidCallback? onSuccess,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final done = await runWrite(context, write, success: success);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) onSuccess?.call();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _busy ? null : _run);
}

/// Full-width primary button with a spinner while its write is in flight.
class WriteButton extends StatelessWidget {
  const WriteButton({
    super.key,
    required this.label,
    required this.write,
    this.success,
    this.onSuccess,
  });

  /// English source strings; translated here.
  final String label;
  final String? success;
  final Future<void> Function() write;
  final VoidCallback? onSuccess;

  @override
  Widget build(BuildContext context) {
    return WriteBuilder(
      builder: (context, run) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: run == null
              ? null
              : () => run(write, success: success, onSuccess: onSuccess),
          child: run == null
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.desk.btnFg,
                  ),
                )
              : Text(context.t(label)),
        ),
      ),
    );
  }
}
