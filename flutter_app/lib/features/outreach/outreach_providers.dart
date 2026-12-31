import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/models/telephony.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/data/repositories/telephony_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Admin and MD manage company sending, templates and integrations.
final canManageOutreachProvider = Provider.autoDispose<bool>((ref) {
  final role = appRoleOf(ref.watch(authProvider.select((auth) => auth.user)));
  return role == AppRole.admin || role == AppRole.md;
});

/// Opens a page in the browser. Tests replace it.
final browserProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

final campaignsProvider = FutureProvider.autoDispose<List<Campaign>>(
  (ref) => ref.watch(outreachRepositoryProvider).campaigns(),
);

final campaignProvider = FutureProvider.autoDispose.family<Campaign, int>(
  (ref, id) => ref.watch(outreachRepositoryProvider).campaign(id),
);

final massEmailProvider = FutureProvider.autoDispose<MassEmail>(
  (ref) => ref.watch(outreachRepositoryProvider).massEmail(),
);

final emailTemplatesProvider = FutureProvider.autoDispose<List<EmailTemplate>>(
  (ref) => ref.watch(outreachRepositoryProvider).emailTemplates(),
);

final mailboxProvider = FutureProvider.autoDispose<Connection>(
  (ref) => ref.watch(outreachRepositoryProvider).mailbox(),
);

typedef CalendarSetup = ({
  Connection calendar,
  Booking booking,
  List<Host> hosts,
});

final calendarProvider = FutureProvider.autoDispose<CalendarSetup>((ref) async {
  final repo = ref.watch(outreachRepositoryProvider);
  final calendar = repo.calendar();
  final booking = repo.booking();
  final hosts = repo.hosts();
  await Future.wait([calendar, booking, hosts]);
  return (calendar: await calendar, booking: await booking, hosts: await hosts);
});

final leadSheetProvider = FutureProvider.autoDispose<LeadSheet>(
  (ref) => ref.watch(outreachRepositoryProvider).leadSheet(),
);

typedef WhatsAppSetup = ({
  WhatsAppConnection connection,
  List<WhatsAppProviderTemplate> templates,
});

final whatsAppSetupProvider = FutureProvider.autoDispose<WhatsAppSetup>((
  ref,
) async {
  final repo = ref.watch(outreachRepositoryProvider);
  final connection = repo.whatsAppConnection();
  final templates = repo.whatsAppTemplates();
  await Future.wait([connection, templates]);
  return (connection: await connection, templates: await templates);
});

typedef TelephonySetup = ({TelephonyConnection connection, MyTelephony me});

final telephonySetupProvider = FutureProvider.autoDispose<TelephonySetup>((
  ref,
) async {
  final repo = ref.watch(telephonyRepositoryProvider);
  final connection = repo.connection();
  final me = repo.me();
  await Future.wait([connection, me]);
  return (connection: await connection, me: await me);
});
