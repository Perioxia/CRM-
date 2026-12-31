import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/features/public/open_page_button.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:share_plus/share_plus.dart';

/// A file chosen on the phone, read only when it is sent.
class PickedUpload {
  const PickedUpload({
    required this.name,
    required this.size,
    required this.read,
  });

  final String name;
  final int size;
  final Future<Uint8List> Function() read;
}

/// Asks for one file with one of [extensions]; null when the person cancels.
typedef UploadPicker = Future<PickedUpload?> Function(List<String> extensions);

final uploadPickerProvider = Provider<UploadPicker>(
  (ref) => (extensions) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (file == null) return null;
    return PickedUpload(
      name: file.name,
      size: await file.length() ?? 0,
      read: file.readAsBytes,
    );
  },
);

/// The phone's equivalent of a download: hands the file or text to the system
/// sheet, where it can be saved, opened or sent.
class FileSharer {
  Future<void> file(Uint8List bytes, String name, Rect? origin) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes)],
          fileNameOverrides: [name],
          sharePositionOrigin: origin,
        ),
      );

  Future<void> text(String text, Rect? origin) => SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: origin),
  );
}

final fileSharerProvider = Provider<FileSharer>((ref) => FileSharer());

/// Where the share sheet points to on a tablet.
Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

/// A link or snippet with copy and share buttons.
class CopyRow extends ConsumerWidget {
  const CopyRow({super.key, required this.title, required this.value});

  /// English source string.
  final String title;
  final String value;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t(title)),
              SelectableText(
                value,
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
            ],
          ),
        ),
        OpenPageButton(value),
        IconButton(
          tooltip: '${context.t('Copy')}: ${context.t(title)}',
          icon: const Icon(Icons.copy, size: 20),
          onPressed: () => runWrite(
            context,
            () => Clipboard.setData(ClipboardData(text: value)),
            success: 'Copied',
          ),
        ),
        IconButton(
          tooltip: '${context.t('Share')}: ${context.t(title)}',
          icon: const Icon(Icons.share_outlined, size: 20),
          onPressed: () => runWrite(
            context,
            () =>
                ref.read(fileSharerProvider).text(value, shareOrigin(context)),
          ),
        ),
      ],
    ),
  );
}
