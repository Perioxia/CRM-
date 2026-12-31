import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/campaigns_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class MassEmailScreen extends StatelessWidget {
  const MassEmailScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<MassEmail>(
    title: 'Mass email',
    provider: massEmailProvider,
    children: (context, data) => [
      Muted(
        context.t(
          'One-shot blast through mailbox/SMTP. Max 25 recipients per send, 100 successful sends per UTC day.',
        ),
      ),
      const SizedBox(height: 8),
      Text(
        context.t('Remaining today: {count}', {'count': data.remainingToday}),
      ),
      const SizedBox(height: 12),
      const _BlastForm(),
      SectionTitle(context.t('Sent blasts')),
      if (data.blasts.isEmpty) Muted(context.t('No blasts yet.')),
      for (final blast in data.blasts)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(blast.subject),
              Muted(
                '${context.t(audienceLabel(blast.audience))} · ${totalsText(context, blast.totals)}',
              ),
            ],
          ),
        ),
    ],
  );
}

class _BlastForm extends ConsumerStatefulWidget {
  const _BlastForm();

  @override
  ConsumerState<_BlastForm> createState() => _BlastFormState();
}

class _BlastFormState extends ConsumerState<_BlastForm> {
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _audience = 'leads';

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send(WriteRunner run) async {
    final subject = _subject.text.trim();
    final yes = await confirmAction(
      context,
      title: context.t('Send mass email?'),
      message: context.t(
        'Email "{name}" to {audience} now? This cannot be undone.',
        {'name': subject, 'audience': context.t(audienceOptions[_audience]!)},
      ),
      confirm: context.t('Send now'),
    );
    if (!yes || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    await runWithNote(
      context,
      run,
      () async {
        try {
          final totals = await ref
              .read(outreachRepositoryProvider)
              .sendMassEmail({
                'subject': subject,
                'body': _body.text,
                'audience': _audience,
              });
          return mounted ? totalsText(context, totals) : '';
        } finally {
          container.invalidate(massEmailProvider);
        }
      },
      onSuccess: () {
        _subject.clear();
        _body.clear();
        setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Field(_subject, 'Subject', onChanged: () => setState(() {})),
      Field(_body, 'Body', lines: 4, onChanged: () => setState(() {})),
      Picker<String>(
        label: 'Audience',
        value: _audience,
        options: audienceOptions,
        onChanged: (value) => setState(() => _audience = value),
      ),
      const SizedBox(height: 12),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed:
              run == null ||
                  _subject.text.trim().isEmpty ||
                  _body.text.trim().isEmpty
              ? null
              : () => _send(run),
          child: Text(context.t('Send now')),
        ),
      ),
    ],
  );
}
