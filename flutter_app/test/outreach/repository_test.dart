
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/data/repositories/telephony_repository.dart';
import 'package:perioxia_crm/main.dart';

import '../admin/harness.dart';
import 'support.dart';

/// Answers every request with a redirect to the provider's consent page.
class _Redirect implements HttpClientAdapter {
  RequestOptions? asked;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    asked = options;
    return ResponseBody.fromString(
      '',
      302,
      headers: {
        'location': ['https://accounts.google.com/o/oauth2/auth?state=signed'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses every captured response', () async {
    final container = adminContainer(outreachServer());
    final outreach = container.read(outreachRepositoryProvider);
    final phone = container.read(telephonyRepositoryProvider);

    expect((await outreach.campaigns()).single.name, 'Outreach QA draft');
    final campaign = await outreach.campaign(1);
    expect(campaign.recipients.first.status, 'skipped');
    expect((await outreach.massEmail()).blasts.single.totals.failed, 6);
    expect((await outreach.emailTemplates()).single.subject, 'Welcome');
    expect((await outreach.mailbox()).google, isFalse);
    expect((await outreach.calendar()).connected, isFalse);
    expect((await outreach.booking()).hostName, 'QA Admin');
    expect((await outreach.hosts()).length, 5);
    expect((await outreach.leadSheet()).lastResult, startsWith('Could not'));
    expect((await outreach.whatsAppConnection()).configured, isTrue);
    expect(await outreach.whatsAppTemplates(), isNotEmpty);
    expect((await phone.connection()).twilio.phoneNumber, '919800000000');
    expect((await phone.me()).companyConfigured, isTrue);
  });

  test('a response without an expected key fails', () async {
    final container = adminContainer(
      AdminServer({
        '/api/mailbox': <String, Object?>{'connected': false},
      }),
    );
    await expectLater(
      container.read(outreachRepositoryProvider).mailbox(),
      throwsA(isA<TypeError>()),
    );
  });

  test('the bundled Voice SDK and its licence are registered', () async {
    final licence = await softphoneLicense().single;
    expect(licence.packages, ['Twilio Voice SDK']);
    expect(
      await rootBundle.loadString('assets/softphone/twilio.min.js'),
      contains('Twilio.Device'),
    );
  });

  test('connecting reads the consent page from the redirect', () async {
    storeSession();
    final adapter = _Redirect();
    final container = ProviderContainer.test(
      retry: noRetry,
      overrides: [httpAdapterProvider.overrideWithValue(adapter)],
    );
    final url = await container
        .read(outreachRepositoryProvider)
        .consentUrl('mailbox', 'google');
    expect(url.host, 'accounts.google.com');
    expect(adapter.asked!.uri.path, '/api/mailbox/oauth/google/start');
    expect(adapter.asked!.followRedirects, isFalse);
    expect(adapter.asked!.headers['Authorization'], 'Bearer access');
  });
}
