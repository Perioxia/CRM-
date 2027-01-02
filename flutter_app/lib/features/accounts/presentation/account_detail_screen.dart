import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/account.dart';
import 'package:perioxia_crm/data/repositories/account_repository.dart';
import 'package:perioxia_crm/features/accounts/presentation/account_form_page.dart';
import 'package:perioxia_crm/features/accounts/providers/accounts_providers.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:url_launcher/url_launcher.dart';

class AccountDetailScreen extends ConsumerWidget {
  const AccountDetailScreen({super.key, required this.accountId});

  final int accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = accountProvider(accountId);
    final role = appRoleOf(ref.watch(authProvider).user);
    final canEdit =
        role == AppRole.manager || role == AppRole.md || role == AppRole.admin;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Account'))),
      body: AsyncView<Account>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (account) => RefreshIndicator(
          onRefresh: () => ref
              .refresh(provider.future)
              .then<void>(
                (_) {},
                onError: (Object error) =>
                    debugPrint('Refresh failed: $error'),
              ),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            children: [
              Section(
                children: [
                  Text(
                    account.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  InfoRow('Website', account.website ?? '—'),
                  InfoRow('Phone', account.phone ?? '—'),
                  InfoRow('GSTIN', account.gstin ?? '—'),
                  InfoRow('Address', account.address ?? '—'),
                  if (account.industry != null)
                    InfoRow('Industry', account.industry!),
                  if (account.linkedinUrl != null &&
                      account.linkedinUrl!.trim().isNotEmpty)
                    _LinkedInRow(account.linkedinUrl!.trim()),
                  if (canEdit) ...[
                    const SizedBox(height: 12),
                    _Actions(account),
                  ],
                ],
              ),
              Section(
                title: 'Contacts',
                children: [
                  if (account.contacts.isEmpty)
                    Text(context.t('No clients linked yet')),
                  for (final contact in account.contacts)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(contact.name),
                      subtitle: contact.email == null
                          ? null
                          : Text(contact.email!),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/clients/${contact.id}'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkedInRow extends StatelessWidget {
  const _LinkedInRow(this.rawUrl);

  final String rawUrl;

  Future<void> _open(BuildContext context) => runWrite(context, () async {
    final normalized =
        rawUrl.startsWith('http://') || rawUrl.startsWith('https://')
        ? rawUrl
        : 'https://$rawUrl';
    final url = Uri.tryParse(normalized);
    if (url == null ||
        !await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw const ApiException(message: 'Could not open the link');
    }
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => _open(context),
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              context.t('LinkedIn'),
              style: TextStyle(color: context.desk.textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              rawUrl,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: context.desk.accent,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Actions extends ConsumerWidget {
  const _Actions(this.account);

  final Account account;

  Future<void> _enrich(WidgetRef ref, WriteRunner run) {
    final repository = ref.read(accountRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    return run(() async {
      await repository.enrich(account.id);
      revision.bump();
    }, success: 'Account enriched');
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete account?',
      message: 'Delete {name}? Contacts must be unlinked first.',
      action: 'Delete',
      args: {'name': account.name},
    );
    if (!confirmed || !context.mounted) return;
    final repository = ref.read(accountRepositoryProvider);
    final router = GoRouter.of(context);
    final container = ProviderScope.containerOf(context);
    await run(
      () => repository.delete(account.id),
      success: 'Account deleted',
      onSuccess: () {
        router.canPop() ? router.pop() : router.go('/accounts');
        container.invalidate(accountListProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => WriteBuilder(
    builder: (context, run) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () =>
              openPage<void>(context, AccountFormPage(account: account)),
          icon: const Icon(Icons.edit_outlined),
          label: Text(context.t('Edit')),
        ),
        OutlinedButton.icon(
          onPressed: run == null ? null : () => _enrich(ref, run),
          icon: const Icon(Icons.auto_fix_high_outlined),
          label: Text(context.t('Enrich')),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: context.desk.error),
          onPressed: run == null ? null : () => _delete(context, ref, run),
          icon: const Icon(Icons.delete_outline),
          label: Text(context.t('Delete')),
        ),
      ],
    ),
  );
}
