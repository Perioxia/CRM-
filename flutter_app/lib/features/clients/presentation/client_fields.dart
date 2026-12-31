import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/client.dart';
import 'package:perioxia_crm/data/repositories/client_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/clients/providers/clients_provider.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Churn risk, shown once the client has invoices to judge by. Tap for why.
class ChurnLine extends ConsumerWidget {
  const ChurnLine({super.key, required this.clientId});

  final int clientId;

  static const _bands = {
    'high': 'Churn high',
    'med': 'Churn med',
    'low': 'Churn low',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(clientChurnProvider(clientId))
      .when(
        loading: () => const SizedBox.shrink(),
        error: (error, _) => ErrorBanner(
          message: context.t(errorMessage(error)),
          onRetry: () => ref.invalidate(clientChurnProvider(clientId)),
        ),
        data: (churn) {
          if (churn.risk == null) return const SizedBox.shrink();
          final tone = switch (churn.band) {
            'high' => context.desk.error,
            'med' => context.desk.warning,
            _ => context.desk.textSecondary,
          };
          return ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            leading: Icon(Icons.warning_amber_rounded, color: tone),
            title: Text(
              context.t(_bands[churn.band] ?? '${churn.band}'),
              style: TextStyle(color: tone),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            expandedAlignment: Alignment.centerLeft,
            children: [for (final reason in churn.reasons) MutedText(reason)],
          );
        },
      );
}

Future<void> _update(
  BuildContext context,
  int clientId,
  Map<String, dynamic> change,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  await container.read(clientRepositoryProvider).updateClient(clientId, change);
  container.invalidate(clientDetailProvider(clientId));
}

class GstinField extends StatefulWidget {
  const GstinField({super.key, required this.client, required this.canEdit});

  final ClientDetail client;
  final bool canEdit;

  @override
  State<GstinField> createState() => _GstinFieldState();
}

class _GstinFieldState extends State<GstinField> {
  late final _gstin = TextEditingController(text: widget.client.gstin);

  @override
  void dispose() {
    _gstin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canEdit) {
      return InfoRow(
        icon: Icons.receipt_outlined,
        label: 'GSTIN',
        value: widget.client.gstin,
      );
    }
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _gstin,
            maxLength: 15,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: context.t('GSTIN'),
              counterText: '',
            ),
          ),
        ),
        const SizedBox(width: 8),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            onPressed: run == null
                ? null
                // An empty string clears it; the server ignores null here.
                : () => run(
                    () => _update(context, widget.client.id, {
                      'gstin': _gstin.text.trim().toUpperCase(),
                    }),
                    success: 'GSTIN saved',
                  ),
            child: Text(context.t('Save')),
          ),
        ),
      ],
    );
  }
}

class AccountField extends ConsumerStatefulWidget {
  const AccountField({super.key, required this.client, required this.canEdit});

  final ClientDetail client;
  final bool canEdit;

  @override
  ConsumerState<AccountField> createState() => _AccountFieldState();
}

class _AccountFieldState extends ConsumerState<AccountField> {
  final _newName = TextEditingController();

  /// Rebuilds the dropdown after a refused change, so it shows the saved value.
  int _refused = 0;

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Future<void> _createAndLink(BuildContext context) async {
    final name = _newName.text.trim();
    if (name.isEmpty) {
      throw const ApiException(message: 'Enter the account name');
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final account = await container
        .read(clientRepositoryProvider)
        .createAccount(name);
    // Cleared now so that a failed link is not retried as a second account.
    _newName.clear();
    container.invalidate(accountOptionsProvider);
    if (!context.mounted) return;
    await _update(context, widget.client.id, {'account_id': account.id});
  }

  Future<void> _link(BuildContext context, int? accountId) async {
    try {
      await _update(context, widget.client.id, {'account_id': accountId});
    } catch (_) {
      if (mounted) setState(() => _refused++);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    final current = InfoRow(
      icon: Icons.apartment_outlined,
      label: 'Account',
      value: client.accountName,
    );
    if (!widget.canEdit) return current;
    return ref
        .watch(accountOptionsProvider)
        .when(
          loading: () =>
              Column(children: [current, const LinearProgressIndicator()]),
          error: (error, _) => Column(
            children: [
              current,
              ErrorBanner(
                message: context.t(errorMessage(error)),
                onRetry: () => ref.invalidate(accountOptionsProvider),
              ),
            ],
          ),
          data: (accounts) {
            final linked = accounts.any((a) => a.id == client.accountId)
                ? client.accountId
                : null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WriteBuilder(
                  builder: (context, run) => DropdownButtonFormField<int?>(
                    key: ValueKey((linked, _refused)),
                    initialValue: linked,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.t('Account'),
                    ),
                    items: [
                      DropdownMenuItem(child: Text(context.t('No account'))),
                      for (final account in accounts)
                        DropdownMenuItem(
                          value: account.id,
                          child: Text(
                            account.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: run == null
                        ? null
                        : (value) => run(
                            () => _link(context, value),
                            success: 'Account updated',
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newName,
                        decoration: InputDecoration(
                          labelText: context.t('New account name'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    WriteBuilder(
                      builder: (context, run) => OutlinedButton(
                        onPressed: run == null
                            ? null
                            : () => run(
                                () => _createAndLink(context),
                                success: 'Account updated',
                              ),
                        child: Text(context.t('Create')),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
  }
}
