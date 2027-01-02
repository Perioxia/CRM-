import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';

final chatFilePickerProvider = Provider<ChatFilePicker>(
  (ref) => () async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    return ChatUpload(
      name: file.name,
      size: await file.length() ?? 0,
      open: file.readAsByteStream,
    );
  },
);

class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({
    super.key,
    required this.maxChars,
    required this.files,
    required this.onSend,
    required this.onSendFile,
    required this.onTyping,
  });

  final int maxChars;

  /// Null when file sharing is off; the attach button is then hidden.
  final ChatFileLimits? files;
  final ValueChanged<String> onSend;
  final void Function(ChatUpload file, String caption) onSendFile;
  final VoidCallback onTyping;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  final _text = TextEditingController();
  ChatUpload? _file;
  String? _problem;
  int? _problemLimit;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final limits = widget.files;
    if (limits == null) return;
    ChatUpload? picked;
    try {
      picked = await ref.read(chatFilePickerProvider)();
    } catch (error) {
      debugPrint('Picking a file failed: ${error.runtimeType}');
      if (mounted) {
        setState(() {
          _problem = 'Could not read the file';
          _problemLimit = null;
        });
      }
      return;
    }
    if (picked == null || !mounted) return;
    final problem = chatFileProblem(picked.name, picked.size, limits);
    final limit = problem == 'File is too large'
        ? chatFileLimit(picked.name, limits)
        : null;
    setState(() {
      _problem = problem;
      _problemLimit = limit;
      _file = problem == null ? picked : null;
    });
  }

  void _send() {
    final text = _text.text.trim();
    final file = _file;
    if (file == null && text.isEmpty) return;
    file == null ? widget.onSend(text) : widget.onSendFile(file, text);
    _text.clear();
    setState(() {
      _file = null;
      _problem = null;
      _problemLimit = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    final length = _text.text.trim().length;
    final limit = file == null
        ? widget.maxChars
        : widget.files!.maxCaptionChars;
    final tooLong = length > limit;
    final canSend = !tooLong && (file != null || length > 0);
    return Material(
      color: context.desk.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (file != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Row(
                  children: [
                    const Icon(Icons.description_outlined, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${file.name} · ${formatBytes(file.size)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: context.t('Remove file'),
                      onPressed: () => setState(() => _file = null),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: Text(
                  _problemLimit == null
                      ? context.t(_problem!)
                      : '${context.t(_problem!)} · ${formatBytes(_problemLimit!)}',
                  style: TextStyle(fontSize: 12, color: context.desk.error),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (widget.files != null)
                  IconButton(
                    tooltip: context.t('Attach a file'),
                    onPressed: _pick,
                    icon: const Icon(Icons.attach_file),
                  )
                else
                  const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (value) {
                      setState(() {});
                      if (value.trim().isNotEmpty) widget.onTyping();
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: context.t(
                        file == null ? 'Type a message' : 'Add a caption',
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.t('Send'),
                  onPressed: canSend ? _send : null,
                  icon: const Icon(Icons.send),
                  color: context.desk.accent,
                ),
              ],
            ),
            if (length > limit - 500)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  '$length/$limit',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11,
                    color: tooLong
                        ? context.desk.error
                        : context.desk.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
