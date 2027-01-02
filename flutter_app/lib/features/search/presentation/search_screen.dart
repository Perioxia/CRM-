import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/search_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/notifications/notification_link.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

final searchResultsProvider = FutureProvider.autoDispose
    .family<List<SearchResult>, String>(
      (ref, query) => ref.watch(searchRepositoryProvider).search(query),
    );

/// Where a result opens for this role, or null when the app has no screen for it.
String? searchResultPath(SearchResult result, AppRole? role) {
  if (result.type == 'client' && role == AppRole.purchase) {
    return appPathForWebLink(result.url, role) ??
        Uri(
          path: '/purchase-invoices',
          queryParameters: {'search': result.title},
        ).toString();
  }
  final path = switch (result.type) {
    'lead' => '/leads/${result.id}',
    'client' => '/clients/${result.id}',
    'invoice' when role == AppRole.purchase => '/purchase-invoice/${result.id}',
    'invoice' => '/invoices/${result.id}',
    _ => null,
  };
  return path != null && canAccess(path, role) ? path : null;
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Search'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SearchField(
              hint: 'Search leads, clients, invoices...',
              onChanged: (query) => setState(() => _query = query),
            ),
          ),
          Expanded(child: _query.length < 2 ? _hint(context) : _results()),
        ],
      ),
    );
  }

  Widget _hint(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Text(
      context.t('Type at least two letters.'),
      textAlign: TextAlign.center,
      style: TextStyle(color: context.desk.textMuted),
    ),
  );

  Widget _results() {
    final results = searchResultsProvider(_query);
    final role = appRoleOf(ref.watch(authProvider).user);
    return AsyncView<List<SearchResult>>(
      value: ref.watch(results),
      onRetry: () => ref.invalidate(results),
      isEmpty: (list) => list.isEmpty,
      emptyTitle: 'No results found',
      emptyIcon: Icons.search_off,
      data: (list) => ListView.builder(
        itemCount: list.length + 1,
        itemBuilder: (context, index) {
          if (index == list.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                context.t('Search shows up to 5 of each kind.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.desk.textMuted),
              ),
            );
          }
          return _tile(context, list[index], role);
        },
      ),
    );
  }

  Widget _tile(BuildContext context, SearchResult result, AppRole? role) {
    final (icon, kind) = switch (result.type) {
      'lead' => (Icons.person_outline, 'Lead'),
      'client' => (Icons.business_outlined, 'Client'),
      'invoice' => (Icons.receipt_long_outlined, 'Invoice'),
      _ => (Icons.description_outlined, result.type),
    };
    final path = searchResultPath(result, role);
    return ListTile(
      leading: Icon(icon, color: context.desk.accent),
      title: Text(result.title),
      subtitle: Text(
        [
          context.t(kind),
          result.subtitle ?? '',
          if (path == null) context.t('Not available in the app for your role'),
        ].where((part) => part.isNotEmpty).join(' · '),
      ),
      trailing: path == null ? null : const Icon(Icons.chevron_right),
      onTap: path == null ? null : () => context.push(path),
    );
  }
}
