import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

/// The roles whose web sidebar carries counts.
const _counted = {AppRole.sales, AppRole.manager, AppRole.md};

/// The web sidebar's counts, keyed by menu path: leads waiting in the pool,
/// overdue appointments and unanswered conversations.
final navBadgesProvider = FutureProvider.autoDispose<Map<String, int>>((
  ref,
) async {
  final role = ref.watch(authProvider.select((auth) => appRoleOf(auth.user)));
  final api = ref.watch(apiClientProvider);
  if (!_counted.contains(role)) return const {};

  Future<int> count(
    String path,
    String key, [
    Map<String, dynamic>? query,
  ]) async {
    try {
      final response = await api.get<dynamic>(path, queryParameters: query);
      return (response.data as Map<String, dynamic>)[key] as int;
    } on DioException catch (error) {
      // As on the web, a count that cannot be read is left off the menu.
      debugPrint('Menu count $path failed: ${error.response?.statusCode}');
      return 0;
    }
  }

  final found = await Future.wait([
    count('/api/leads', 'total', {'unassigned': true, 'limit': 1}),
    count('/api/meetings/summary', 'overdue'),
    count('/api/whatsapp/threads', 'total', {'unanswered': true, 'limit': 1}),
  ]);
  return {
    '/leads/unassigned': found[0],
    '/appointments': found[1],
    '/conversations': found[2],
  };
});

/// Whether this sign-in is for a company's sandbox copy. The sign-in response
/// does not say, so the profile is asked.
final sandboxProvider = FutureProvider.autoDispose<bool>((ref) async {
  final company = ref.watch(
    authProvider.select((auth) => auth.user?.companyId),
  );
  if (company == null) return false;
  return (await ref.watch(authRepositoryProvider).getMe()).isSandbox;
});
