import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class EmailTemplatesScreen extends ConsumerWidget {
  const EmailTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(canManageOutreachProvider);
    return LoadedScreen<List<EmailTemplate>>(
      title: 'Email templates',
      provider: emailTemplatesProvider,
      children: (context, templates) => [
        Muted(context.t('Reusable subject and body for email campaigns.')),
        const SizedBox(height: 12),
        if (canManage) const _TemplateForm(),
        const SizedBox(height: 8),
        if (templates.isEmpty) Text(context.t('No email templates yet')),
        for (final template in templates)
          _Template(
            key: ValueKey(template.id),
            template: template,
            canManage: canManage,
          ),
      ],
    );
  }
}

class _TemplateForm extends ConsumerStatefulWidget {
  const _TemplateForm();

  @override
  ConsumerState<_TemplateForm> createState() => _TemplateFormState();
}

class _TemplateFormState extends ConsumerState<_TemplateForm> {
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _ready =>
      [_name, _subject, _body].every((field) => field.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(context.t('New template')),
      Field(_name, 'Name', onChanged: () => setState(() {})),
      Field(_subject, 'Subject', onChanged: () => setState(() {})),
      Field(_body, 'Body', lines: 5, onChanged: () => setState(() {})),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null || !_ready
              ? null
              : () => run(
                  () =>
                      ref.read(outreachRepositoryProvider).createEmailTemplate({
                        'name': _name.text.trim(),
                        'subject': _subject.text.trim(),
                        'body': _body.text,
                      }),
                  success: 'Template saved',
                  onSuccess: () {
                    _name.clear();
                    _subject.clear();
                    _body.clear();
                    setState(() {});
                    ref.invalidate(emailTemplatesProvider);
                  },
                ),
          child: Text(context.t('Save')),
        ),
      ),
    ],
  );
}

class _Template extends ConsumerWidget {
  const _Template({super.key, required this.template, required this.canManage});

  final EmailTemplate template;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(template.name, style: Theme.of(context).textTheme.titleSmall),
        Muted(template.subject),
        const SizedBox(height: 8),
        Text(template.body),
        if (canManage)
          Align(
            alignment: Alignment.centerRight,
            child: WriteBuilder(
              builder: (context, run) => TextButton(
                onPressed: run == null
                    ? null
                    : () async {
                        final yes = await confirmAction(
                          context,
                          title: context.t('Delete template?'),
                          message: template.name,
                          confirm: context.t('Delete'),
                          destructive: true,
                        );
                        if (!yes || !context.mounted) return;
                        await run(
                          () => ref
                              .read(outreachRepositoryProvider)
                              .deleteEmailTemplate(template.id),
                          success: 'Template deleted',
                          onSuccess: () =>
                              ref.invalidate(emailTemplatesProvider),
                        );
                      },
                child: Text(context.t('Delete')),
              ),
            ),
          ),
      ],
    ),
  );
}
