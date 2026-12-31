import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Whether mail or meetings go through the person's own account.
class ConnectionNote extends ConsumerWidget {
  const ConnectionNote({super.key, required this.calendar});

  /// The calendar connection rather than the mailbox.
  final bool calendar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = calendar ? calendarProvider : mailboxProvider;
    return ref
        .watch(provider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (error, _) => TextButton(
            onPressed: () => ref.invalidate(provider),
            child: Text(
              '${context.t(errorMessage(error))} ${context.t('Retry')}',
            ),
          ),
          data: (connection) {
            if (connection.connected) {
              return MutedText(
                context.t(
                  calendar
                      ? 'Also creating an event on {email}'
                      : 'Sending from {email}',
                  {'email': connection.email ?? ''},
                ),
              );
            }
            final router = GoRouter.maybeOf(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MutedText(
                  context.t(
                    calendar
                        ? 'Saves in CRM only. Connect Google or Outlook to push site visits to your calendar.'
                        : 'Sending via company SMTP. Connect Gmail or Outlook to send from your mailbox and log replies.',
                  ),
                ),
                if (router != null)
                  TextButton(
                    onPressed: () => router.push(
                      calendar ? '/settings/calendar' : '/settings/email',
                    ),
                    child: Text(
                      context.t(
                        calendar ? 'Calendar settings' : 'Email settings',
                      ),
                    ),
                  ),
              ],
            );
          },
        );
  }
}

class SendEmailSheet extends ConsumerStatefulWidget {
  const SendEmailSheet({super.key, required this.parent, this.toEmail});

  final ActivityParent parent;

  /// The record's address; the person types one when there is none.
  final String? toEmail;

  @override
  ConsumerState<SendEmailSheet> createState() => _SendEmailSheetState();
}

class _SendEmailSheetState extends ConsumerState<SendEmailSheet> {
  final _to = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();

  bool get _hasAddress => (widget.toEmail ?? '').trim().isNotEmpty;

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final to = _to.text.trim();
    final subject = _subject.text.trim();
    final body = _body.text.trim();
    if (!_hasAddress && !to.contains('@')) {
      throw const ApiException(message: 'Enter an email address');
    }
    if (subject.isEmpty || body.isEmpty) {
      throw const ApiException(message: 'Enter a subject and a message.');
    }
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await container
          .read(recordToolsRepositoryProvider)
          .sendEmail(
            widget.parent,
            subject: subject,
            body: body,
            toEmail: _hasAddress ? null : to,
          );
    } finally {
      // A failed delivery is still recorded in the history.
      container.read(activityRevisionProvider.notifier).bump();
    }
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'Send email',
    children: [
      const ConnectionNote(calendar: false),
      if (_hasAddress)
        MutedText('${context.t('To')}: ${widget.toEmail}')
      else
        TextField(
          controller: _to,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: context.t('To')),
        ),
      TextField(
        controller: _subject,
        maxLength: 200,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: context.t('Subject')),
      ),
      TextField(
        controller: _body,
        minLines: 4,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: context.t('Message')),
      ),
      WriteButton(
        label: 'Send email',
        success: 'Email sent',
        write: _send,
        onSuccess: () => Navigator.pop(context),
      ),
    ],
  );
}
