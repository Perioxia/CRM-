import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class EinvoiceScreen extends StatelessWidget {
  const EinvoiceScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<EinvoiceConnection>(
    title: 'GST e-invoice (IRN)',
    provider: einvoiceProvider,
    children: (context, connection) => [
      Text(
        context.t(
          'NIC/IRP or GSP credentials. Without them, no IRN can be generated in production.',
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          StatusBadge(label: connection.live ? 'Live' : 'Stub'),
          if (connection.gstNumber != null)
            Text(
              context.t('Seller GSTIN: {gstin}', {
                'gstin': connection.gstNumber,
              }),
            ),
        ],
      ),
      const SizedBox(height: 12),
      _EinvoiceForm(connection: connection),
    ],
  );
}

class _EinvoiceForm extends ConsumerStatefulWidget {
  const _EinvoiceForm({required this.connection});

  final EinvoiceConnection connection;

  @override
  ConsumerState<_EinvoiceForm> createState() => _EinvoiceFormState();
}

class _EinvoiceFormState extends ConsumerState<_EinvoiceForm> {
  late final _url = TextEditingController(text: widget.connection.baseUrl);
  late final _user = TextEditingController(text: widget.connection.username);
  late final _clientId = TextEditingController(
    text: widget.connection.clientId,
  );
  final _password = TextEditingController();
  final _secret = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _clientId.dispose();
    _password.dispose();
    _secret.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
    bool set = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      obscureText: secret,
      autocorrect: false,
      enableSuggestions: !secret,
      decoration: InputDecoration(
        labelText: context.t(label),
        hintText: set ? context.t('unchanged') : null,
        floatingLabelBehavior: set ? FloatingLabelBehavior.always : null,
      ),
    ),
  );

  Future<void> _save(WriteRunner run) async {
    final url = _url.text.trim();
    final ok = await confirmAction(
      context,
      title: context.t('Save e-invoice credentials?'),
      message: url.isEmpty
          ? context.t(
              'Without a base URL, no IRN can be generated in production.',
            )
          : context.t('Invoices will be registered through {url}.', {
              'url': url,
            }),
      confirm: context.t('Save'),
    );
    if (!ok || !mounted) return;
    final password = _password.text.trim();
    final secret = _secret.text.trim();
    await run(
      () => ref.read(settingsRepositoryProvider).saveEinvoice({
        'base_url': url,
        'username': _user.text.trim(),
        'client_id': _clientId.text.trim(),
        if (password.isNotEmpty) 'password': password,
        if (secret.isNotEmpty) 'client_secret': secret,
      }),
      success: 'Saved',
      onSuccess: () {
        _password.clear();
        _secret.clear();
        ref.invalidate(einvoiceProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _field(_url, 'Base URL'),
      _field(_user, 'Username'),
      _field(
        _password,
        'Password',
        secret: true,
        set: widget.connection.passwordSet,
      ),
      _field(_clientId, 'Client ID'),
      _field(
        _secret,
        'Client secret',
        secret: true,
        set: widget.connection.clientSecretSet,
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null ? null : () => _save(run),
          child: Text(context.t('Save')),
        ),
      ),
    ],
  );
}
