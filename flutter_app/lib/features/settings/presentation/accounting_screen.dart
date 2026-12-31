import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

const _providers = {'tally': 'Tally', 'quickbooks': 'QuickBooks'};

class AccountingScreen extends StatelessWidget {
  const AccountingScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<AccountingState>(
    title: 'Accounting sync',
    provider: accountingProvider,
    children: (context, state) => [
      Text(
        context.t(
          'Push invoices to Tally or QuickBooks. Set a Tally URL to push to a live Tally gateway; without one (and for QuickBooks) a stub records the mapping without a live call.',
        ),
      ),
      SectionTitle(context.t('Connection')),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            state.connected
                ? context.t('Connected ({provider})', {
                    'provider': _providers[state.provider] ?? state.provider,
                  })
                : context.t('Disconnected'),
          ),
          if (state.connected) StatusBadge(label: state.live ? 'Live' : 'Stub'),
        ],
      ),
      if (state.lastError != null)
        Text(
          context.t('Last error: {error}', {'error': state.lastError}),
          style: TextStyle(color: context.desk.error),
        ),
      const SizedBox(height: 12),
      _Connection(state: state),
      SectionTitle(context.t('Last sync items')),
      if (state.items.isEmpty) Muted(context.t('No invoices synced yet.')),
      for (final item in state.items)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('Invoice #{id}', {'id': item.invoiceId})),
              Muted(
                [
                  _providers[item.provider] ?? item.provider,
                  context.t(statusLabel(item.status)),
                  if (item.ref case final ref?)
                    ref.length > 8 ? ref.substring(0, 8) : ref,
                ].join(' · '),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Connection extends ConsumerStatefulWidget {
  const _Connection({required this.state});

  final AccountingState state;

  @override
  ConsumerState<_Connection> createState() => _ConnectionState();
}

class _ConnectionState extends ConsumerState<_Connection> {
  late String _provider = _providers.containsKey(widget.state.provider)
      ? widget.state.provider!
      : 'tally';
  late final _url = TextEditingController(text: widget.state.tallyUrl);
  late final _company = TextEditingController(text: widget.state.tallyCompany);

  @override
  void dispose() {
    _url.dispose();
    _company.dispose();
    super.dispose();
  }

  SettingsRepository get _repo => ref.read(settingsRepositoryProvider);

  void _reload() => ref.invalidate(accountingProvider);

  Future<void> _connect(WriteRunner run) async {
    final name = _providers[_provider]!;
    final ok = await confirmAction(
      context,
      title: context.t('Connect {provider}?', {'provider': name}),
      message: context.t('Invoices can then be pushed to {provider}.', {
        'provider': name,
      }),
      confirm: context.t('Connect'),
    );
    if (!ok || !mounted) return;
    var live = false;
    await run(
      () async => live = await _repo.connectAccounting({
        'provider': _provider,
        if (_provider == 'tally') ...{
          'tally_url': _url.text.trim(),
          'tally_company_name': _company.text.trim(),
        },
      }),
      onSuccess: () {
        showNote(
          context,
          context.t('Connected {provider} ({mode})', {
            'provider': name,
            'mode': context.t(live ? 'Live' : 'Stub'),
          }),
        );
        _reload();
      },
    );
  }

  Future<void> _disconnect(WriteRunner run) async {
    final ok = await confirmAction(
      context,
      title: context.t('Disconnect accounting?'),
      message: context.t('Invoices are no longer pushed to {provider}.', {
        'provider': _providers[widget.state.provider] ?? widget.state.provider,
      }),
      confirm: context.t('Disconnect'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await run(
      _repo.disconnectAccounting,
      success: 'Disconnected',
      onSuccess: _reload,
    );
  }

  Future<void> _sync(WriteRunner run) async {
    final ok = await confirmAction(
      context,
      title: context.t('Sync invoices?'),
      message: context.t('Push invoices to {provider} now.', {
        'provider': _providers[widget.state.provider] ?? widget.state.provider,
      }),
      confirm: context.t('Sync invoices'),
    );
    if (!ok || !mounted) return;
    ({int pushed, int skipped, int unchanged, int failed})? result;
    await run(
      () async => result = await _repo.syncAccounting(),
      onSuccess: () {
        showNote(
          context,
          context.t(
            'Pushed {pushed}, skipped {skipped}, unchanged {unchanged}, failed {failed}',
            {
              'pushed': result!.pushed,
              'skipped': result!.skipped,
              'unchanged': result!.unchanged,
              'failed': result!.failed,
            },
          ),
        );
        _reload();
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Picker<String>(
        label: 'Provider',
        value: _provider,
        options: _providers,
        translate: false,
        onChanged: (value) => setState(() => _provider = value),
      ),
      if (_provider == 'tally') ...[
        const SizedBox(height: 12),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: context.t('Tally URL (leave blank for stub)'),
            hintText: 'http://localhost:9000',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _company,
          decoration: InputDecoration(
            labelText: context.t('Tally company name'),
          ),
        ),
        const SizedBox(height: 4),
        Muted(
          context.t(
            'Re-connect after changing these. The Tally gateway is a LAN service; reach it from where this server runs.',
          ),
        ),
      ],
      const SizedBox(height: 12),
      WriteBuilder(
        builder: (context, run) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              style: tallButton,
              onPressed: run == null ? null : () => _connect(run),
              child: Text(context.t('Connect')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: tallButton,
              onPressed: run == null || !widget.state.connected
                  ? null
                  : () => _sync(run),
              icon: const Icon(Icons.sync),
              label: Text(context.t('Sync invoices')),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: tallButton,
              onPressed: run == null || !widget.state.connected
                  ? null
                  : () => _disconnect(run),
              child: Text(context.t('Disconnect')),
            ),
          ],
        ),
      ),
    ],
  );
}
