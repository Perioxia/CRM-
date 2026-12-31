import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/documents/files.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The server lets only admin and md export or erase personal data.
bool canHandlePersonalData(AppRole? role) =>
    role == AppRole.admin || role == AppRole.md;

/// "Export data" and "Erase PII" of a lead or client.
class PrivacySection extends ConsumerWidget {
  const PrivacySection({
    super.key,
    required this.kind,
    required this.id,
    required this.name,
    required this.onErased,
  });

  /// `leads` or `clients`.
  final String kind;
  final int id;
  final String name;
  final VoidCallback onErased;

  String get _record => kind == 'leads' ? 'lead' : 'client';

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final sharer = ref.read(fileSharerProvider);
    final origin = shareOrigin(context);
    final data = await ref
        .read(recordToolsRepositoryProvider)
        .exportPersonalData(kind, id);
    await sharer.file(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
      '$_record-$id-export.json',
      origin,
    );
  }

  Future<void> _erase(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final repository = ref.read(recordToolsRepositoryProvider);
    final yes = await confirmAction(
      context,
      title: context.t('Erase PII'),
      message: context.t(
        kind == 'leads'
            ? 'Erase personal data on the lead {name}? This cannot be undone.'
            : 'Erase personal data on the contact {name}? Invoices are kept. This cannot be undone.',
        {'name': name},
      ),
      confirm: context.t('Erase PII'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await run(
      () => repository.erasePersonalData(kind, id),
      success: 'Personal data erased',
      onSuccess: onErased,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Privacy',
    child: WriteBuilder(
      builder: (context, run) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          Builder(
            builder: (context) => OutlinedButton.icon(
              onPressed: run == null
                  ? null
                  : () => run(() => _export(context, ref)),
              icon: const Icon(Icons.download_outlined),
              label: Text(context.t('Export data')),
            ),
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: context.desk.error,
            ),
            onPressed: run == null ? null : () => _erase(context, ref, run),
            icon: const Icon(Icons.person_off_outlined),
            label: Text(context.t('Erase PII')),
          ),
        ],
      ),
    ),
  );
}
