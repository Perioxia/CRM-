import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final manages = role == AppRole.admin || role == AppRole.md;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Privacy (GDPR / DPDP)'))),
      body: FormList(
        children: [
          Text(
            context.t(
              'Export or erase lead and client personal data. Tax invoices are not deleted.',
            ),
          ),
          SectionTitle(context.t('Your account')),
          WriteBuilder(
            builder: (context, run) => OutlinedButton.icon(
              style: tallButton,
              onPressed: run == null
                  ? null
                  : () => run(() async {
                      final data = await ref
                          .read(settingsRepositoryProvider)
                          .myData();
                      await ref.read(textFileSharerProvider)(
                        'my-data.json',
                        'application/json',
                        const JsonEncoder.withIndent('  ').convert(data),
                      );
                    }),
              icon: const Icon(Icons.download_outlined),
              label: Text(context.t('Download my data')),
            ),
          ),
          if (manages) ...[
            SectionTitle(context.t('Retention')),
            InlineView<int>(
              value: ref.watch(retentionDaysProvider),
              onRetry: () => ref.invalidate(retentionDaysProvider),
              data: (days) => _Retention(days: days),
            ),
          ],
        ],
      ),
    );
  }
}

class _Retention extends ConsumerStatefulWidget {
  const _Retention({required this.days});

  final int days;

  @override
  ConsumerState<_Retention> createState() => _RetentionState();
}

class _RetentionState extends ConsumerState<_Retention> {
  late final _days = TextEditingController(text: '${widget.days}');
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  Future<void> _apply(WriteRunner run) async {
    final ok = await confirmAction(
      context,
      title: context.t('Apply retention now?'),
      message: context.t(
        'Personal data on trashed leads older than {days} days is erased. This cannot be undone.',
        {'days': widget.days},
      ),
      confirm: context.t('Apply now'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    var erased = 0;
    await run(
      () async =>
          erased = await ref.read(settingsRepositoryProvider).applyRetention(),
      onSuccess: () => showNote(
        context,
        context.t('Erased {count} trashed lead(s).', {'count': erased}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: WriteBuilder(
      builder: (context, run) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _days,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: context.t('Lead trash retention (days, 0 = off)'),
            ),
            validator: (value) {
              final days = int.tryParse(value?.trim() ?? '');
              return days == null || days < 0 || days > 3650
                  ? context.t('Enter a number from 0 to 3650')
                  : null;
            },
          ),
          const SizedBox(height: 4),
          Muted(
            context.t(
              'Apply erases PII on leads already in trash older than this many days.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: tallButton,
            onPressed: run == null
                ? null
                : () {
                    if (!_form.currentState!.validate()) return;
                    run(
                      () => ref
                          .read(settingsRepositoryProvider)
                          .saveRetention(int.parse(_days.text.trim())),
                      success: 'Saved',
                      onSuccess: () => ref.invalidate(retentionDaysProvider),
                    );
                  },
            child: Text(context.t('Save')),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: tallButton,
            onPressed: run == null || widget.days == 0
                ? null
                : () => _apply(run),
            child: Text(context.t('Apply now')),
          ),
        ],
      ),
    ),
  );
}
