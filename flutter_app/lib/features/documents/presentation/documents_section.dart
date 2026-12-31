import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/repositories/document_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/documents/files.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Files attached to a lead or client.
class DocumentsSection extends StatelessWidget {
  const DocumentsSection({super.key, required this.owner});

  final DocumentOwner owner;

  @override
  Widget build(BuildContext context) => ExpandCard(
    title: 'Documents',
    child: _Documents(owner: owner),
  );
}

class _Documents extends ConsumerWidget {
  const _Documents({required this.owner});

  final DocumentOwner owner;

  Future<void> _upload(BuildContext context, WidgetRef ref) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final file = await ref.read(uploadPickerProvider)(documentExtensions);
    if (file == null) return;
    final extension = file.name.split('.').last.toLowerCase();
    if (!documentExtensions.contains(extension)) {
      throw const ApiException(message: 'This file type is not supported.');
    }
    if (file.size > maxDocumentBytes) {
      throw const ApiException(
        message: 'File too large. Maximum size is 10 MB.',
      );
    }
    await container
        .read(documentRepositoryProvider)
        .upload(owner, file.name, await file.read());
    container.invalidate(documentsProvider(owner));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = documentsProvider(owner);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WriteBuilder(
          builder: (context, run) => OutlinedButton.icon(
            onPressed: run == null
                ? null
                : () => run(() => _upload(context, ref)),
            icon: run == null
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file_outlined),
            label: Text(context.t('Upload File')),
          ),
        ),
        AsyncView<List<CrmDocument>>(
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          data: (documents) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (documents.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: MutedText(context.t('No documents uploaded')),
                ),
              for (final document in documents)
                _DocumentTile(
                  key: ValueKey(document.id),
                  owner: owner,
                  document: document,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DocumentTile extends ConsumerWidget {
  const _DocumentTile({super.key, required this.owner, required this.document});

  final DocumentOwner owner;
  final CrmDocument document;

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    final sharer = ref.read(fileSharerProvider);
    final origin = shareOrigin(context);
    final bytes = await ref
        .read(documentRepositoryProvider)
        .download(document.id);
    await sharer.file(bytes, document.filename, origin);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final yes = await confirmAction(
      context,
      title: context.t('Delete document'),
      message: context.t('Delete document "{name}"?', {
        'name': document.filename,
      }),
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await run(() async {
      await container.read(documentRepositoryProvider).delete(document.id);
      container.invalidate(documentsProvider(owner));
    }, success: 'Document deleted');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    // The server lets a rep delete only their own uploads.
    final canDelete =
        appRoleOf(user) != AppRole.sales || document.uploadedById == user?.id;
    return WriteBuilder(
      builder: (context, run) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.description_outlined),
        title: Text(document.filename),
        subtitle: Text(
          [
            ?document.uploadedByName,
            formatDate(document.createdAt),
          ].join(' · '),
        ),
        onTap: run == null ? null : () => run(() => _download(context, ref)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: context.t('Download'),
              icon: const Icon(Icons.download_outlined),
              onPressed: run == null
                  ? null
                  : () => run(() => _download(context, ref)),
            ),
            if (canDelete)
              IconButton(
                tooltip: context.t('Delete'),
                icon: const Icon(Icons.delete_outline),
                onPressed: run == null
                    ? null
                    : () => _delete(context, ref, run),
              ),
          ],
        ),
      ),
    );
  }
}
