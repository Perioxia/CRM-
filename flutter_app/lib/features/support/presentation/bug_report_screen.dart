import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _imageExts = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.heic',
  '.heif',
  '.bmp',
  '.svg',
};
const _videoExts = {'.mp4', '.mov', '.avi', '.mkv', '.webm', '.m4v', '.3gp'};

IconData _fileIcon(String name) {
  final ext = chatExtension(name);
  if (_imageExts.contains(ext)) return Icons.image_outlined;
  if (_videoExts.contains(ext)) return Icons.videocam_outlined;
  return Icons.insert_drive_file_outlined;
}

const _categories = [
  'Bug',
  'UI Issue',
  'Feature Request',
  'Performance',
  'Other',
];
const _maxFiles = 5;
const _maxFileBytes = 10 * 1024 * 1024;
const _minChars = 10;

class BugReportFile {
  const BugReportFile({
    required this.name,
    required this.size,
    required this.open,
  });

  final String name;
  final int size;
  final Stream<List<int>> Function() open;
}

/// Screenshots and screen recordings chosen by the person.
final bugReportPickerProvider =
    Provider<Future<List<BugReportFile>> Function()>(
      (ref) => () async {
        final picked = await FilePicker.pickFiles(type: FileType.media);
        return [
          for (final file in picked)
            BugReportFile(
              name: file.name,
              size: await file.length() ?? 0,
              open: file.readAsByteStream,
            ),
        ];
      },
    );

/// Returns the server's answer.
Future<String> sendBugReport(
  ApiClient api, {
  required String message,
  required String category,
  required List<BugReportFile> files,
}) async {
  final form = FormData.fromMap({'message': message, 'category': category});
  for (final file in files) {
    form.files.add(
      MapEntry(
        'files',
        MultipartFile.fromStream(file.open, file.size, filename: file.name),
      ),
    );
  }
  final response = await api.post<dynamic>(
    ApiEndpoints.bugReport,
    data: form,
    options: Options(receiveTimeout: const Duration(seconds: 90)),
  );
  return (response.data as Map<String, dynamic>)['message'] as String;
}

class BugReportScreen extends ConsumerStatefulWidget {
  const BugReportScreen({super.key});

  @override
  ConsumerState<BugReportScreen> createState() => _BugReportScreenState();
}

class _BugReportScreenState extends ConsumerState<BugReportScreen> {
  final _message = TextEditingController();
  final _files = <BugReportFile>[];
  String _category = _categories.first;
  String? _problem;

  /// The server's answer to the last report.
  String? _sent;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final List<BugReportFile> picked;
    try {
      picked = await ref.read(bugReportPickerProvider)();
    } catch (error) {
      debugPrint('Picking files failed: ${error.runtimeType}');
      if (mounted) setState(() => _problem = 'Could not read the file');
      return;
    }
    if (!mounted) return;
    setState(() {
      _problem = null;
      for (final file in picked) {
        if (file.size > _maxFileBytes) {
          _problem = 'Each file must be 10 MB or less.';
        } else if (_files.length >= _maxFiles) {
          _problem = 'At most 5 files can be attached.';
        } else {
          _files.add(file);
        }
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _sent = null);
    _sent = await sendBugReport(
      ref.read(apiClientProvider),
      message: _message.text.trim(),
      category: _category,
      files: _files,
    );
  }

  void _clear() => setState(() {
    _message.clear();
    _files.clear();
    _category = _categories.first;
  });

  @override
  Widget build(BuildContext context) {
    final ready = _message.text.trim().length >= _minChars;
    final user = ref.watch(authProvider).user;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Report a Bug'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            context.t("Found something broken? Let us know and we'll fix it."),
            style: TextStyle(fontSize: 13, color: context.desk.textSecondary),
          ),
          const SizedBox(height: 16),
          if (_sent != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                context.t(_sent!),
                style: TextStyle(color: context.desk.success),
              ),
            ),
          Text(context.t('Category')),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final category in _categories)
                ChoiceChip(
                  label: Text(context.t(category)),
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _message,
            minLines: 6,
            maxLines: 12,
            maxLength: 5000,
            onChanged: (_) => setState(() => _sent = null),
            decoration: InputDecoration(
              labelText: context.t('Describe the Issue'),
              alignLabelWithHint: true,
              helperText: context.t('At least 10 characters.'),
            ),
          ),
          const SizedBox(height: 12),
          for (final file in _files)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(_fileIcon(file.name)),
              title: Text(
                file.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(formatBytes(file.size)),
              trailing: IconButton(
                tooltip: context.t('Remove file'),
                onPressed: () => setState(() => _files.remove(file)),
                icon: const Icon(Icons.close),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _files.length >= _maxFiles ? null : _pick,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(context.t('Add screenshots or videos')),
          ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.t(_problem!),
                style: TextStyle(fontSize: 12, color: context.desk.error),
              ),
            ),
          const SizedBox(height: 20),
          if (ready)
            WriteButton(
              label: 'Submit Bug Report',
              write: _submit,
              onSuccess: _clear,
            )
          else
            FilledButton(
              onPressed: null,
              child: Text(context.t('Submit Bug Report')),
            ),
          if (user != null) ...[
            SectionTitle(context.t('Reporter Details')),
            InfoRow(context.t('Name'), user.fullName),
            InfoRow(context.t('Email'), user.email),
            InfoRow(context.t('Role'), context.t(roleLabel(user.role))),
          ],
        ],
      ),
    );
  }
}
