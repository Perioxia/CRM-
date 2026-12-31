import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/softphone/call_platform.dart';
import 'package:perioxia_crm/features/softphone/softphone_controller.dart';
import 'package:perioxia_crm/features/softphone/softphone_engine.dart';
import 'package:perioxia_crm/main.dart';

import '../admin/harness.dart';
import '../ui/fixtures.dart';

/// A response captured from the local backend.
dynamic sample(String name) =>
    jsonDecode(File('test/outreach/fixtures/$name.json').readAsStringSync());

Map<String, Object?> get samples => {
  '/api/campaigns': sample('campaigns'),
  '/api/campaigns/1': sample('campaign'),
  '/api/mass-email': sample('mass_email'),
  '/api/email-templates': sample('email_templates'),
  '/api/mailbox': sample('mailbox'),
  '/api/calendar': sample('calendar'),
  '/api/meetings/booking': sample('booking'),
  '/api/users': sample('users'),
  '/api/import/sheets': sample('lead_sheet'),
  '/api/whatsapp/connection': sample('whatsapp_connection'),
  '/api/whatsapp/templates': sample('whatsapp_templates'),
  '/api/telephony/connection': sample('telephony_connection'),
  '/api/telephony/me': sample('telephony_me'),
};

AdminServer outreachServer() => AdminServer(samples);

/// `METHOD path body` of everything that changed something.
List<String> writes(AdminServer server) => [
  for (final call in server.writes)
    [
      call.method,
      call.path,
      if (call.body != null) jsonEncode(call.body),
    ].join(' '),
];

class FakeEngine implements SoftphoneEngine {
  final _events = StreamController<SoftphoneEvent>.broadcast(sync: true);

  /// `name` or `name argument-as-json`.
  final commands = <String>[];
  bool loaded = false;
  bool disposed = false;

  void emit(String type, {int? code, String? message, String? from}) => _events
      .add(SoftphoneEvent(type, code: code, message: message, from: from));

  @override
  Stream<SoftphoneEvent> get events => _events.stream;

  @override
  Widget get view => const SizedBox();

  @override
  Future<void> load() async => loaded = true;

  @override
  Future<void> command(String name, [Object? argument]) async =>
      commands.add(argument == null ? name : '$name ${jsonEncode(argument)}');

  @override
  Future<void> dispose() async => disposed = true;
}

class FakePlatform extends CallPlatform {
  bool microphone = true;
  final log = <String>[];

  @override
  Future<bool> requestMicrophone() async => microphone;

  @override
  Future<void> startCallService({
    required String title,
    required String text,
    required String channel,
  }) async => log.add('start $title');

  @override
  Future<void> stopCallService() async => log.add('stop');
}

typedef Phone = ({
  ProviderContainer container,
  AdminServer server,
  List<FakeEngine> engines,
  FakePlatform platform,
});

/// A server with Twilio set up and the two calls that start the softphone.
AdminServer phoneServer() => outreachServer()
  ..replies['/api/telephony/twilio/token'] = {
    'token': 'voice-token',
    'identity': 'user:1',
    'from_phone': '+919800000000',
  }
  ..replies['/api/telephony/twilio/calls'] = {
    'id': 11,
    'to_phone': '9800000002',
    'to_e164': '+919800000002',
  };

/// Waits for requests made through the fake server to be answered.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

Phone softphone(AdminServer server, {AppRole role = AppRole.sales}) {
  storeSession();
  final engines = <FakeEngine>[];
  final platform = FakePlatform();
  final container = ProviderContainer.test(
    retry: noRetry,
    overrides: [
      httpAdapterProvider.overrideWithValue(server),
      authProvider.overrideWith(() => FixedAuth(signedIn(role))),
      callPlatformProvider.overrideWithValue(platform),
      softphoneEngineProvider.overrideWithValue(() {
        engines.add(FakeEngine());
        return engines.last;
      }),
    ],
  );
  container.listen(softphoneProvider, (_, _) {});
  return (
    container: container,
    server: server,
    engines: engines,
    platform: platform,
  );
}
