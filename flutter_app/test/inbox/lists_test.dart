import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/data/repositories/meeting_repository.dart';
import 'package:perioxia_crm/data/repositories/notification_repository.dart';
import 'package:perioxia_crm/data/repositories/search_repository.dart';
import 'package:perioxia_crm/data/repositories/whatsapp_repository.dart';

import 'helpers.dart';

/// Every list the inbox screens read: the real captured response must yield its
/// rows, and a response without the key must throw rather than look empty.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApi api;
  late ProviderContainer container;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    api = FakeApi();
    container = ProviderContainer.test(
      overrides: [httpAdapterProvider.overrideWithValue(api)],
      retry: (_, _) => null,
    );
  });

  void list(
    String name, {
    required String route,
    required String sample,
    required String key,
    required Future<Iterable<Object?>> Function() load,
  }) {
    group(name, () {
      test('parses the real sample', () async {
        api.ok(route, fixture(sample));
        expect(await load(), isNotEmpty);
      });

      test('throws when "$key" is missing', () async {
        api.ok(route, {...fixtureMap(sample)}..remove(key));
        await expectLater(load(), throwsA(isA<TypeError>()));
      });
    });
  }

  ChatRepository chat() => container.read(chatRepositoryProvider);
  MeetingRepository meetings() => container.read(meetingRepositoryProvider);
  WhatsAppRepository whatsApp() => container.read(whatsAppRepositoryProvider);

  list(
    'chat conversations',
    route: 'GET /api/chat/conversations',
    sample: 'chat_conversations',
    key: 'items',
    load: () async => (await chat().conversations()).items,
  );
  list(
    'chat team members',
    route: 'GET /api/chat/conversations/2',
    sample: 'chat_team_conversation',
    key: 'members',
    load: () async => (await chat().conversation(2)).members,
  );
  list(
    'chat messages',
    route: 'GET /api/chat/conversations/1/messages',
    sample: 'chat_messages',
    key: 'items',
    load: () async => (await chat().messages(1)).items,
  );
  list(
    'chat directory',
    route: 'GET /api/chat/directory',
    sample: 'chat_directory',
    key: 'items',
    load: () => chat().directory(''),
  );
  list(
    'chat sync',
    route: 'GET /api/chat/sync',
    sample: 'chat_sync',
    key: 'conversations',
    load: () async => (await chat().sync()).lastSeqs.keys,
  );
  list(
    'meetings',
    route: 'GET /api/meetings',
    sample: 'meetings',
    key: 'items',
    load: () async => (await meetings().list()).items,
  );
  list(
    'lead choices',
    route: 'GET /api/leads',
    sample: 'leads_search',
    key: 'items',
    load: () => meetings().searchLeads('Inbox'),
  );
  list(
    'notifications',
    route: 'GET /api/notifications',
    sample: 'notifications',
    key: 'notifications',
    load: () async =>
        (await container
                .read(notificationRepositoryProvider)
                .getNotifications())
            .notifications,
  );
  list(
    'WhatsApp threads',
    route: 'GET /api/whatsapp/threads',
    sample: 'whatsapp_threads',
    key: 'items',
    load: () async => (await whatsApp().threads(unanswered: false)).items,
  );
  list(
    'WhatsApp messages',
    route: 'GET /api/whatsapp/messages',
    sample: 'whatsapp_messages',
    key: 'items',
    load: () async => (await whatsApp().messages(leadId: 49)).items,
  );
  list(
    'WhatsApp templates',
    route: 'GET /api/whatsapp/templates',
    sample: 'whatsapp_templates',
    key: 'items',
    load: () => whatsApp().templates(),
  );
  list(
    'search results',
    route: 'GET /api/search',
    sample: 'search',
    key: 'results',
    load: () => container.read(searchRepositoryProvider).search('Konkan'),
  );

  test('chat status and meeting counts parse the real samples', () async {
    api
      ..ok('GET /api/chat/status', fixture('chat_status'))
      ..ok('GET /api/meetings/summary', fixture('meetings_summary'));
    final status = await chat().status();
    expect(status.userId, 3);
    expect(status.files!.accept, contains('.pdf'));
    final counts = await meetings().summary();
    expect(
      counts.totalScheduled,
      fixtureMap('meetings_summary')['total_scheduled'],
    );
  });
}
