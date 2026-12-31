import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

/// Loading, error with retry, empty and data states of an [AsyncValue].
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.data,
    this.isEmpty,
    this.emptyTitle = 'Nothing here yet',
    this.emptySubtitle,
    this.emptyIcon = Icons.inbox_outlined,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) data;
  final bool Function(T data)? isEmpty;

  /// English source strings; translated here.
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    const loading = AppLoadingIndicator();
    if (value.isLoading && value.hasError && !value.hasValue) return loading;
    return value.when(
      loading: () => loading,
      error: (error, _) => ScrollableFill(
        child: ErrorBanner(
          message: context.t(errorMessage(error)),
          onRetry: onRetry,
        ),
      ),
      data: (result) {
        if (!(isEmpty?.call(result) ?? false)) return data(result);
        return ScrollableFill(
          child: EmptyState(
            icon: emptyIcon,
            title: context.t(emptyTitle),
            subtitle: emptySubtitle == null ? null : context.t(emptySubtitle!),
          ),
        );
      },
    );
  }
}
