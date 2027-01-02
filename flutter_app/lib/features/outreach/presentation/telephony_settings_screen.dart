import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/telephony.dart';
import 'package:perioxia_crm/data/repositories/telephony_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/softphone/softphone_controller.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class TelephonySettingsScreen extends ConsumerWidget {
  const TelephonySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(canManageOutreachProvider);
    return LoadedScreen<TelephonySetup>(
      title: 'Telephony',
      provider: telephonySetupProvider,
      children: (context, setup) {
        final twilio =
            setup.connection.twilio.configured || setup.me.companyConfigured;
        return [
          Muted(
            context.t(
              'In-app softphone via Twilio, plus optional Exotel click-to-call.',
            ),
          ),
          SectionTitle(context.t('My softphone')),
          Text(
            context.t(
              twilio
                  ? 'Company Twilio is configured. Call from a lead or client page.'
                  : 'Company Twilio is not configured yet. Ask an admin or MD to finish Settings → Telephony.',
            ),
            style: TextStyle(
              color: twilio ? context.desk.success : context.desk.warning,
            ),
          ),
          const SizedBox(height: 8),
          _MyForm(me: setup.me),
          if (canManage) ...[
            SectionTitle(context.t('Twilio softphone')),
            Muted(
              context.t(
                twilio ? 'Twilio is configured.' : 'Not configured yet.',
              ),
            ),
            CopyRow(
              context.t('Phone number Voice webhook'),
              '${AppConstants.apiBaseUrl}/api/telephony/twilio/inbound',
            ),
            CopyRow(
              context.t('TwiML App Voice URL'),
              '${AppConstants.apiBaseUrl}/api/telephony/twilio/voice',
            ),
            const SizedBox(height: 8),
            _TwilioForm(connection: setup.connection, configured: twilio),
            SectionTitle(context.t('Exotel click-to-call')),
            Muted(
              context.t(
                'We dial the agent’s phone, then the customer. Set your user phone so you can be called.',
              ),
            ),
            Muted(
              context.t(
                setup.connection.exotelConfigured
                    ? 'Exotel is configured.'
                    : 'Not configured yet.',
              ),
            ),
            const SizedBox(height: 8),
            _ExotelForm(connection: setup.connection),
          ],
        ];
      },
    );
  }
}

class _MyForm extends ConsumerStatefulWidget {
  const _MyForm({required this.me});

  final MyTelephony me;

  @override
  ConsumerState<_MyForm> createState() => _MyFormState();
}

class _MyFormState extends ConsumerState<_MyForm> {
  final _number = TextEditingController();
  bool _ring = true;

  @override
  void initState() {
    super.initState();
    _fill(widget.me);
  }

  @override
  void didUpdateWidget(_MyForm old) {
    super.didUpdateWidget(old);
    if (old.me != widget.me) _fill(widget.me);
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _fill(MyTelephony me) {
    _number.text = me.twilioPhoneNumber ?? '';
    _ring = me.ringMobile;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Muted(
        context.t(
          'Personal phone on file: {phone}. When ring-mobile is on, inbound calls also ring that number.',
          {'phone': widget.me.phone ?? context.t('not set')},
        ),
      ),
      const SizedBox(height: 12),
      Field(
        _number,
        'My Twilio DID (optional)',
        hint: 'leave blank to use company Twilio number',
        keyboard: TextInputType.phone,
      ),
      Muted(
        context.t(
          'Do not put your personal mobile here. Outbound calls always show the company Twilio number as caller ID; this field is for inbound DID routing only.',
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.t('Also ring my mobile for inbound calls')),
        value: _ring,
        onChanged: (value) => setState(() => _ring = value),
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null
              ? null
              : () => run(() async {
                  final saved = await ref
                      .read(telephonyRepositoryProvider)
                      .saveMe(
                        twilioPhoneNumber: _number.text.trim(),
                        ringMobile: _ring,
                      );
                  if (mounted) setState(() => _fill(saved));
                }, success: 'Settings saved'),
          child: Text(context.t('Save my settings')),
        ),
      ),
    ],
  );
}

/// A field the server only returns once the provider is fully set up is left
/// out when it is empty both there and here, so saving does not wipe it.
String? _changed(TextEditingController field, String? loaded) {
  final value = field.text.trim();
  return value.isEmpty && (loaded ?? '').isEmpty ? null : value;
}

class _TwilioForm extends ConsumerStatefulWidget {
  const _TwilioForm({required this.connection, required this.configured});

  final TelephonyConnection connection;
  final bool configured;

  @override
  ConsumerState<_TwilioForm> createState() => _TwilioFormState();
}

class _TwilioFormState extends ConsumerState<_TwilioForm> {
  final _account = TextEditingController();
  final _token = TextEditingController();
  final _keySid = TextEditingController();
  final _keySecret = TextEditingController();
  final _app = TextEditingController();
  final _number = TextEditingController();
  final _user = TextEditingController();
  bool _ring = true;
  late TwilioSetup _loaded;

  @override
  void initState() {
    super.initState();
    _fill(widget.connection.twilio);
  }

  @override
  void didUpdateWidget(_TwilioForm old) {
    super.didUpdateWidget(old);
    if (old.connection != widget.connection) _fill(widget.connection.twilio);
  }

  @override
  void dispose() {
    for (final field in [
      _account,
      _token,
      _keySid,
      _keySecret,
      _app,
      _number,
      _user,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  void _fill(TwilioSetup twilio) {
    _loaded = twilio;
    _account.text = twilio.accountSid ?? '';
    _keySid.text = twilio.apiKeySid ?? '';
    _app.text = twilio.twimlAppSid ?? '';
    _number.text = twilio.phoneNumber ?? '';
    _user.text = twilio.defaultUserId?.toString() ?? '';
    _ring = twilio.ringMobileDefault;
  }

  Future<void> _save(WriteRunner run) async {
    final yes = await confirmAction(
      context,
      title: context.t('Save Twilio settings?'),
      message: context.t('Calls for your whole company use these settings.'),
      confirm: context.t('Save Twilio'),
    );
    if (!yes || !mounted) return;
    final token = _token.text.trim();
    final secret = _keySecret.text.trim();
    final container = ProviderScope.containerOf(context, listen: false);
    await run(() async {
      final saved = await ref.read(telephonyRepositoryProvider).saveConnection({
        'twilio_account_sid': ?_changed(_account, _loaded.accountSid),
        'twilio_api_key_sid': ?_changed(_keySid, _loaded.apiKeySid),
        'twilio_twiml_app_sid': ?_changed(_app, _loaded.twimlAppSid),
        'twilio_phone_number': ?_changed(_number, _loaded.phoneNumber),
        'twilio_ring_mobile_default': _ring,
        'twilio_default_user_id': int.tryParse(_user.text) ?? 0,
        if (token.isNotEmpty) 'twilio_auth_token': token,
        if (secret.isNotEmpty) 'twilio_api_key_secret': secret,
      });
      _token.clear();
      _keySecret.clear();
      if (mounted) setState(() => _fill(saved.twilio));
      container.invalidate(telephonySetupProvider);
      unawaited(container.read(softphoneProvider.notifier).refresh());
    }, success: 'Settings saved');
  }

  @override
  Widget build(BuildContext context) {
    final unchanged = widget.configured ? 'unchanged' : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(_account, 'Account SID', code: true),
        Field(_token, 'Auth token', hint: unchanged, secret: true),
        Field(_keySid, 'API key SID', code: true),
        Field(_keySecret, 'API key secret', hint: unchanged, secret: true),
        Field(_app, 'TwiML App SID', code: true),
        Field(
          _number,
          'Company Twilio number',
          hint: '+91…',
          keyboard: TextInputType.phone,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _user,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: context.t('Default inbound user id'),
              hintText: context.t('fallback when caller is unknown'),
            ),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.t('Ring agent mobile by default')),
          value: _ring,
          onChanged: (value) => setState(() => _ring = value),
        ),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            style: tallButton,
            onPressed: run == null ? null : () => _save(run),
            child: Text(context.t('Save Twilio')),
          ),
        ),
      ],
    );
  }
}

class _ExotelForm extends ConsumerStatefulWidget {
  const _ExotelForm({required this.connection});

  final TelephonyConnection connection;

  @override
  ConsumerState<_ExotelForm> createState() => _ExotelFormState();
}

class _ExotelFormState extends ConsumerState<_ExotelForm> {
  final _sid = TextEditingController();
  final _key = TextEditingController();
  final _token = TextEditingController();
  final _subdomain = TextEditingController();
  final _caller = TextEditingController();
  late TelephonyConnection _loaded;

  @override
  void initState() {
    super.initState();
    _fill(widget.connection);
  }

  @override
  void didUpdateWidget(_ExotelForm old) {
    super.didUpdateWidget(old);
    if (old.connection != widget.connection) _fill(widget.connection);
  }

  @override
  void dispose() {
    for (final field in [_sid, _key, _token, _subdomain, _caller]) {
      field.dispose();
    }
    super.dispose();
  }

  void _fill(TelephonyConnection connection) {
    _loaded = connection;
    _sid.text = connection.sid ?? '';
    _subdomain.text = connection.subdomain;
    _caller.text = connection.callerId ?? '';
  }

  Future<void> _save(WriteRunner run) async {
    final yes = await confirmAction(
      context,
      title: context.t('Save Exotel settings?'),
      message: context.t('Calls for your whole company use these settings.'),
      confirm: context.t('Save Exotel'),
    );
    if (!yes || !mounted) return;
    final key = _key.text.trim();
    final token = _token.text.trim();
    final container = ProviderScope.containerOf(context, listen: false);
    await run(() async {
      final saved = await ref.read(telephonyRepositoryProvider).saveConnection({
        'sid': ?_changed(_sid, _loaded.sid),
        'subdomain': _subdomain.text.trim(),
        'caller_id': ?_changed(_caller, _loaded.callerId),
        if (key.isNotEmpty) 'api_key': key,
        if (token.isNotEmpty) 'api_token': token,
      });
      _key.clear();
      _token.clear();
      if (mounted) setState(() => _fill(saved));
      container.invalidate(telephonySetupProvider);
    }, success: 'Settings saved');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Field(_sid, 'Account SID', code: true),
      Field(_key, 'API key (defaults to SID)', hint: 'optional', code: true),
      Field(
        _token,
        'API token',
        hint: widget.connection.exotelConfigured ? 'unchanged' : null,
        secret: true,
      ),
      Field(_subdomain, 'Subdomain', code: true),
      Field(_caller, 'ExoPhone / Caller ID', keyboard: TextInputType.phone),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null ? null : () => _save(run),
          child: Text(context.t('Save Exotel')),
        ),
      ),
    ],
  );
}
