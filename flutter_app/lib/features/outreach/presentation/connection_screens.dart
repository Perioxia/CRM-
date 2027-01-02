import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Sign-in happens in the browser, so the screen reloads when the app is
/// brought back.
class _ReloadOnReturn extends StatefulWidget {
  const _ReloadOnReturn({required this.reload, required this.child});

  final VoidCallback reload;
  final Widget child;

  @override
  State<_ReloadOnReturn> createState() => _ReloadOnReturnState();
}

class _ReloadOnReturnState extends State<_ReloadOnReturn> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => widget.reload());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Connect buttons for a mailbox or calendar that is not connected yet.
class _Providers extends ConsumerWidget {
  const _Providers({
    required this.kind,
    required this.connection,
    required this.googleLabel,
    required this.microsoftLabel,
    required this.unavailable,
  });

  /// `mailbox` or `calendar`, as in the API path.
  final String kind;
  final Connection connection;
  final String googleLabel;
  final String microsoftLabel;
  final String unavailable;

  Future<void> _connect(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    String provider,
  ) => run(() async {
    final url = await ref
        .read(outreachRepositoryProvider)
        .consentUrl(kind, provider);
    if (!await ref.read(browserProvider)(url)) throw cannotOpenBrowser;
  }, success: 'Finish connecting in the browser, then come back here.');

  @override
  Widget build(BuildContext context, WidgetRef ref) => WriteBuilder(
    builder: (context, run) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          style: tallButton,
          onPressed: run == null || !connection.google
              ? null
              : () => _connect(context, ref, run, 'google'),
          child: Text(context.t(googleLabel)),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: run == null || !connection.microsoft
              ? null
              : () => _connect(context, ref, run, 'microsoft'),
          child: Text(context.t(microsoftLabel)),
        ),
        if (!connection.google && !connection.microsoft) ...[
          const SizedBox(height: 8),
          Muted(context.t(unavailable)),
        ],
      ],
    ),
  );
}

Widget _connectedAs(BuildContext context, Connection connection) => Text(
  context.t('Connected as {email}', {
    'email': connection.provider == null
        ? '${connection.email}'
        : '${connection.email} (${connection.provider})',
  }),
);

Widget _problem(BuildContext context, String message) => Padding(
  padding: const EdgeInsets.only(top: 4),
  child: Text(
    context.t(message),
    style: TextStyle(fontSize: 12, color: context.desk.error),
  ),
);

Widget _oauthBanner(
  BuildContext context, {
  required String message,
  required bool isError,
}) {
  final color = isError ? context.desk.error : context.desk.success;
  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      border: Border.all(color: color.withValues(alpha: 0.35)),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Icon(
          isError ? Icons.error_outline : Icons.check_circle_outline,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            context.t(message),
            style: TextStyle(fontSize: 13, color: color),
          ),
        ),
      ],
    ),
  );
}

String _mailboxErrorCopy(String code) => switch (code) {
  'denied' => 'Mailbox connection was cancelled or denied.',
  'provider' => 'That email provider is not available.',
  _ => 'Could not connect mailbox.',
};

String _calendarErrorCopy(String code) => switch (code) {
  'denied' => 'Calendar connection was cancelled or denied.',
  'provider' => 'That calendar provider is not available.',
  _ => 'Could not connect calendar.',
};

class EmailSettingsScreen extends ConsumerWidget {
  const EmailSettingsScreen({super.key, this.oauthStatus, this.oauthError});

  final String? oauthStatus;
  final String? oauthError;

  Future<void> _sync(BuildContext context, WidgetRef ref, WriteRunner run) =>
      runWithNote(context, run, () async {
        final count = await ref.read(outreachRepositoryProvider).syncMailbox();
        ref.invalidate(mailboxProvider);
        return context.mounted
            ? context.t('Imported {count} matching message(s).', {
                'count': count,
              })
            : '';
      });

  Future<void> _disconnect(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    String email,
  ) async {
    final yes = await confirmAction(
      context,
      title: context.t('Disconnect mailbox?'),
      message: email,
      confirm: context.t('Disconnect'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await run(
      () => ref.read(outreachRepositoryProvider).disconnectMailbox(),
      success: 'Mailbox disconnected.',
      onSuccess: () => ref.invalidate(mailboxProvider),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authProvider).user?.email ?? '';
    return _ReloadOnReturn(
      reload: () => ref.invalidate(mailboxProvider),
      child: LoadedScreen<Connection>(
        title: 'Email',
        provider: mailboxProvider,
        children: (context, mailbox) => [
          Muted(
            context.t(
              'Connect Gmail or Outlook to send from CRM and log matching mail on leads, clients, and deals.',
            ),
          ),
          const SizedBox(height: 16),
          if (oauthError != null && oauthError!.isNotEmpty)
            _oauthBanner(
              context,
              message: _mailboxErrorCopy(oauthError!),
              isError: true,
            ),
          if (oauthStatus == 'success')
            _oauthBanner(
              context,
              message: 'Mailbox connected.',
              isError: false,
            ),
          if (mailbox.connected) ...[
            _connectedAs(context, mailbox),
            if (mailbox.status == 'error')
              _problem(
                context,
                'Mailbox reported an error. Reconnect or sync again.',
              ),
            if (mailbox.lastSyncedAt != null)
              Muted(
                '${context.t('Last sync')}: ${formatDateTime(mailbox.lastSyncedAt)}',
              ),
            const SizedBox(height: 12),
            WriteBuilder(
              builder: (context, run) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: run == null
                        ? null
                        : () => _sync(context, ref, run),
                    icon: const Icon(Icons.sync, size: 18),
                    label: Text(context.t('Sync now')),
                  ),
                  OutlinedButton.icon(
                    onPressed: run == null
                        ? null
                        : () => _disconnect(
                            context,
                            ref,
                            run,
                            mailbox.email ?? '',
                          ),
                    icon: const Icon(Icons.link_off, size: 18),
                    label: Text(context.t('Disconnect')),
                  ),
                ],
              ),
            ),
          ] else ...[
            Text(
              context.t(
                'No mailbox connected for {email}. SMTP still works for outbound send.',
                {'email': email},
              ),
            ),
            const SizedBox(height: 12),
            _Providers(
              kind: 'mailbox',
              connection: mailbox,
              googleLabel: 'Connect Gmail',
              microsoftLabel: 'Connect Outlook',
              unavailable: 'Email OAuth is not configured on this server. Ask an operator to set Google/Microsoft OAuth client credentials and add mailbox callback URLs.',
            ),
          ],
        ],
      ),
    );
  }
}

class CalendarSettingsScreen extends ConsumerWidget {
  const CalendarSettingsScreen({super.key, this.oauthStatus, this.oauthError});

  final String? oauthStatus;
  final String? oauthError;

  Future<void> _pull(BuildContext context, WidgetRef ref, WriteRunner run) =>
      runWithNote(context, run, () async {
        final result = await ref
            .read(outreachRepositoryProvider)
            .pullCalendar();
        return context.mounted
            ? context.t(
                'Pulled events: {created} created, {updated} updated.',
                {'created': result.created, 'updated': result.updated},
              )
            : '';
      });

  Future<void> _disconnect(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    String email,
  ) async {
    final yes = await confirmAction(
      context,
      title: context.t('Disconnect calendar?'),
      message: email,
      confirm: context.t('Disconnect'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await run(
      () => ref.read(outreachRepositoryProvider).disconnectCalendar(),
      success: 'Calendar disconnected.',
      onSuccess: () => ref.invalidate(calendarProvider),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(authProvider).user?.email ?? '';
    final canManage = ref.watch(canManageOutreachProvider);
    return _ReloadOnReturn(
      reload: () => ref.invalidate(calendarProvider),
      child: LoadedScreen<CalendarSetup>(
        title: 'Calendar',
        provider: calendarProvider,
        children: (context, setup) {
          final calendar = setup.calendar;
          final booking = setup.booking;
          return [
            Muted(
              context.t(
                'Push CRM meetings to Google Calendar or Outlook. CRM stays the source of truth.',
              ),
            ),
            const SizedBox(height: 16),
            if (oauthError != null && oauthError!.isNotEmpty)
              _oauthBanner(
                context,
                message: _calendarErrorCopy(oauthError!),
                isError: true,
              ),
            if (oauthStatus == 'success')
              _oauthBanner(
                context,
                message:
                    'Calendar connected. New meetings will appear on this calendar.',
                isError: false,
              ),
            if (calendar.connected) ...[
              _connectedAs(context, calendar),
              if (calendar.status == 'error')
                _problem(
                  context,
                  'Calendar reported an error. Reconnect and try again.',
                ),
              const SizedBox(height: 12),
              WriteBuilder(
                builder: (context, run) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: run == null || calendar.status != 'active'
                          ? null
                          : () => _pull(context, ref, run),
                      child: Text(context.t('Pull events from calendar')),
                    ),
                    OutlinedButton.icon(
                      onPressed: run == null
                          ? null
                          : () => _disconnect(
                              context,
                              ref,
                              run,
                              calendar.email ?? '',
                            ),
                      icon: const Icon(Icons.link_off, size: 18),
                      label: Text(context.t('Disconnect')),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Text(
                context.t(
                  'No calendar connected for {email}. Meetings still save in the CRM.',
                  {'email': email},
                ),
              ),
              const SizedBox(height: 12),
              _Providers(
                kind: 'calendar',
                connection: calendar,
                googleLabel: 'Connect Google Calendar',
                microsoftLabel: 'Connect Outlook calendar',
                unavailable: 'Calendar OAuth is not configured. Add Google/Microsoft client credentials and calendar callback URLs.',
              ),
            ],
            SectionTitle(context.t('Booking page')),
            if (booking.isLive && booking.publicPath != null) ...[
              CopyRow(
                context.t('Public link'),
                '${AppConstants.apiBaseUrl}${booking.publicPath}',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => runWrite(context, () async {
                    final url = Uri.parse(
                      '${AppConstants.apiBaseUrl}${booking.publicPath}',
                    );
                    if (!await ref.read(browserProvider)(url)) {
                      throw cannotOpenBrowser;
                    }
                  }),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(context.t('Open')),
                ),
              ),
            ],
            if (canManage)
              _BookingForm(booking: booking, hosts: setup.hosts)
            else
              Text(
                booking.isLive
                    ? context.t('Live as /book/{slug} with {host}.', {
                        'slug': booking.slug,
                        'host': booking.hostName,
                      })
                    : context.t(
                        'No booking page is live. Ask an admin to set a slug and host.',
                      ),
              ),
          ];
        },
      ),
    );
  }
}

class _BookingForm extends ConsumerStatefulWidget {
  const _BookingForm({required this.booking, required this.hosts});

  final Booking booking;
  final List<Host> hosts;

  @override
  ConsumerState<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends ConsumerState<_BookingForm> {
  final _slug = TextEditingController();

  /// 0 is no host.
  int _host = 0;

  @override
  void initState() {
    super.initState();
    _fill(widget.booking);
  }

  @override
  void didUpdateWidget(_BookingForm old) {
    super.didUpdateWidget(old);
    if (old.booking != widget.booking) _fill(widget.booking);
  }

  @override
  void dispose() {
    _slug.dispose();
    super.dispose();
  }

  void _fill(Booking booking) {
    _slug.text = booking.slug ?? '';
    _host = booking.hostUserId ?? 0;
  }

  Future<void> _save(WriteRunner run) async {
    final slug = _slug.text.trim();
    final booking = widget.booking;
    if (booking.isLive && (slug.isEmpty || _host == 0)) {
      final yes = await confirmAction(
        context,
        title: context.t('Take the booking page offline?'),
        message: '/book/${booking.slug}',
        confirm: context.t('Take offline'),
        destructive: true,
      );
      if (!yes || !mounted) return;
    }
    await runWithNote(context, run, () async {
      final saved = await ref
          .read(outreachRepositoryProvider)
          .saveBooking(
            slug: slug.isEmpty ? null : slug,
            hostUserId: _host == 0 ? null : _host,
          );
      ref.invalidate(calendarProvider);
      return mounted
          ? context.t(
              saved.isLive
                  ? 'Booking page is live.'
                  : 'Booking page is not live.',
            )
          : '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final options = {
      0: context.t('Select a host'),
      for (final host in widget.hosts) host.id: host.name,
    };
    // The saved host may be outside the team the user list is scoped to.
    options.putIfAbsent(_host, () => widget.booking.hostName ?? '#$_host');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(_slug, 'Slug', hint: 'site-visits', code: true),
        Picker<int>(
          label: 'Host',
          value: _host,
          options: options,
          translate: false,
          onChanged: (value) => setState(() => _host = value),
        ),
        const SizedBox(height: 12),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            style: tallButton,
            onPressed: run == null ? null : () => _save(run),
            child: Text(context.t('Save booking link')),
          ),
        ),
      ],
    );
  }
}
