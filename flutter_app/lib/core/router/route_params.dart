import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/not_found_screen.dart';

/// Builds with the numeric path parameter [name], or shows not-found when it is
/// not a positive integer.
Widget withId(
  GoRouterState state,
  Widget Function(int id) build, [
  String name = 'id',
]) {
  final id = int.tryParse(state.pathParameters[name] ?? '');
  return id == null || id <= 0 ? const NotFoundScreen() : build(id);
}
