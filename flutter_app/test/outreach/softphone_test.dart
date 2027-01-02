import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/softphone/softphone_controller.dart';

import '../admin/harness.dart';
import 'support.dart';

extension on Phone {
  SoftphoneState get state => container.read(softphoneProvider);
  SoftphoneController get controller =>
      container.read(softphoneProvider.notifier);
  FakeEngine get engine => engines.single;
}

/// A softphone that has registered.
Future<Phone> registered([AdminServer? server]) async {
  final phone = softphone(server ?? phoneServer());
  await settle();
  phone.engine.emit('registered');
  return phone;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('registers the Voice SDK with a fresh token', () async {
    final phone = await registered();
    expect(phone.engine.loaded, isTrue);
    expect(phone.engine.commands, ['start "voice-token"']);
    expect(phone.state.enabled, isTrue);
    expect(phone.state.ready, isTrue);
    expect(writes(phone.server), ['POST /api/telephony/twilio/token']);
  });

  test('stays off when the company has no Twilio', () async {
    final server = phoneServer();
    (server.routes['/api/telephony/connection']
            as Map)['twilio']['configured'] =
        false;
    final phone = softphone(server);
    await settle();
    expect(phone.state.enabled, isFalse);
    expect(phone.state.error, isEmpty);
    expect(phone.engines, isEmpty);
    expect(writes(server), isEmpty);
  });

  test('the platform admin has no softphone', () async {
    final server = phoneServer();
    softphone(server, role: AppRole.platformAdmin);
    await settle();
    expect(server.sent, isEmpty);
  });

  test('unreadable Twilio secrets are explained', () async {
    final server = phoneServer()
      ..failures['/api/telephony/twilio/token'] = (502, 'Could not mint');
    final phone = softphone(server);
    await settle();
    expect(phone.state.enabled, isFalse);
    expect(phone.state.error, startsWith('Twilio secrets cannot be read'));
  });

  test('a failed refresh keeps the working phone', () async {
    final phone = await registered();
    phone.server.failures['/api/telephony/connection'] = (503, 'Down');
    await phone.controller.refresh();
    expect(phone.state.ready, isTrue);
    expect(phone.state.error, 'Down');
    expect(phone.engine.disposed, isFalse);
  });

  test('places a call: logs it, then dials the number returned', () async {
    final phone = await registered();
    await phone.controller.placeCall(
      leadId: 7,
      toPhone: '9800000002',
      label: 'Asha',
    );
    expect(
      writes(phone.server).last,
      'POST /api/telephony/twilio/calls {"lead_id":7,"to_phone":"9800000002"}',
    );
    expect(
      phone.engine.commands.last,
      'connect {"To":"+919800000002","CallLogId":"11"}',
    );
    expect(phone.platform.log, ['start Asha']);
    expect(phone.state.status, CallStatus.connecting);

    phone.engine.emit('ringing');
    expect(phone.state.status, CallStatus.ringing);
    phone.engine.emit('accept');
    expect(phone.state.status, CallStatus.open);

    await phone.controller.toggleMute();
    expect(phone.engine.commands.last, 'mute true');
    expect(phone.state.muted, isTrue);

    await phone.controller.hangUp();
    expect(phone.engine.commands.last, 'hangup');
    expect(phone.state.status, CallStatus.idle);
    expect(phone.state.muted, isFalse);
    expect(phone.platform.log.last, 'stop');
  });

  test('places a call with dealId and forwards deal_id', () async {
    final phone = await registered();
    await phone.controller.placeCall(
      dealId: 42,
      toPhone: '9800000002',
      label: 'Big Deal',
    );
    expect(
      writes(phone.server).last,
      'POST /api/telephony/twilio/calls {"deal_id":42,"to_phone":"9800000002"}',
    );
  });

  test('no microphone: no call log and no dialling', () async {
    final phone = await registered();
    phone.platform.microphone = false;
    await expectLater(
      phone.controller.placeCall(clientId: 3, toPhone: '98'),
      throwsA(anything),
    );
    expect(writes(phone.server), ['POST /api/telephony/twilio/token']);
    expect(phone.state.status, CallStatus.idle);
    expect(phone.state.error, startsWith('Allow microphone'));
  });

  test('hanging up while dialling does not connect afterwards', () async {
    final phone = await registered();
    final dialling = phone.controller.placeCall(leadId: 7, toPhone: '98');
    await phone.controller.hangUp();
    await dialling;
    expect(phone.engine.commands, ['start "voice-token"', 'hangup']);
    expect(phone.state.status, CallStatus.idle);
  });

  test('the server refusing the call is shown and rethrown', () async {
    final phone = await registered();
    phone.server.failures['/api/telephony/twilio/calls'] = (
      400,
      'Destination phone is required',
    );
    await expectLater(
      phone.controller.placeCall(leadId: 7, toPhone: '98'),
      throwsA(anything),
    );
    expect(phone.state.error, 'Destination phone is required');
    expect(phone.state.status, CallStatus.idle);
  });

  test('an incoming call is answered or declined', () async {
    final phone = await registered();
    phone.engine.emit('incoming', from: '+919800000009');
    expect(phone.state.status, CallStatus.incoming);
    expect(phone.state.remoteLabel, '+919800000009');
    await phone.controller.accept();
    expect(phone.engine.commands.last, 'accept');
    phone.engine.emit('accept');
    expect(phone.state.status, CallStatus.open);
    phone.engine.emit('ended');
    expect(phone.state.status, CallStatus.idle);

    phone.engine.emit('incoming', from: '+919800000009');
    await phone.controller.decline();
    expect(phone.engine.commands.last, 'reject');
    expect(phone.state.status, CallStatus.idle);
  });

  test('declines an answered call that has no microphone', () async {
    final phone = await registered();
    phone.platform.microphone = false;
    phone.engine.emit('incoming', from: '+91');
    await phone.controller.accept();
    expect(phone.engine.commands.last, 'reject');
    expect(phone.state.error, startsWith('Allow microphone'));
  });

  test('a rejected call explains 31005', () async {
    final phone = await registered();
    phone.engine.emit('incoming', from: '+91');
    phone.engine.emit('callError', code: 31005, message: 'UnknownError');
    expect(phone.state.status, CallStatus.idle);
    expect(phone.state.error, startsWith('Call failed (31005)'));
  });

  test('a second, silent device error does not hide the first', () async {
    final phone = await registered();
    phone.engine.emit(
      'deviceError',
      code: 20101,
      message: 'AccessTokenInvalid',
    );
    phone.engine.emit('deviceError');
    expect(phone.state.error, 'AccessTokenInvalid');
  });

  test('renews the token before it expires', () async {
    final phone = await registered();
    phone.engine.emit('tokenWillExpire');
    await settle();
    expect(phone.engine.commands.last, 'updateToken "voice-token"');
  });

  test('closing the session drops the device', () async {
    final phone = await registered();
    final engine = phone.engine;
    phone.container.dispose();
    expect(engine.disposed, isTrue);
  });
}
