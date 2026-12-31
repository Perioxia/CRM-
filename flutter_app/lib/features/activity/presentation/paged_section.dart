import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

/// A paged list inside a longer page, with a button for the next page.
class PagedSection<T> extends ConsumerStatefulWidget {
  const PagedSection({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyText,
  });

  final PageFetcher<T> fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// English source string; translated here.
  final String emptyText;

  @override
  ConsumerState<PagedSection<T>> createState() => _PagedSectionState<T>();
}

class _PagedSectionState<T> extends ConsumerState<PagedSection<T>> {
  late final _rows = PagedListController<T>(
    (skip, limit) => widget.fetch(skip, limit),
  );

  @override
  void initState() {
    super.initState();
    _rows.reload();
  }

  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => _rows.reload());
    ref.listen(activityRevisionProvider, (_, _) => _rows.refresh());
    return ListenableBuilder(
      listenable: _rows,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in _rows.items) widget.itemBuilder(context, item),
          if (_rows.error != null)
            ErrorBanner(
              message: context.t(errorMessage(_rows.error!)),
              onRetry: _rows.retry,
            )
          else if (_rows.isLoading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: AppLoadingIndicator(),
            )
          else if (_rows.items.isEmpty)
            MutedText(context.t(widget.emptyText))
          else if (_rows.hasMore)
            TextButton(
              onPressed: _rows.loadMore,
              child: Text(context.t('Load more')),
            ),
        ],
      ),
    );
  }
}
