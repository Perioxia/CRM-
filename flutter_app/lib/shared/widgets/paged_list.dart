import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

/// One page from the server. [total] is null when the endpoint does not count;
/// a short page then marks the end.
typedef PageResult<T> = ({List<T> items, int? total});

typedef PageFetcher<T> = Future<PageResult<T>> Function(int skip, int limit);

class PagedListController<T> extends ChangeNotifier {
  PagedListController(this._fetch, {this.pageSize = 30});

  final PageFetcher<T> _fetch;
  final int pageSize;

  List<T> _items = [];
  int? _total;
  Object? _error;
  bool _loading = false;
  bool _hasMore = true;
  bool _started = false;
  bool _firstPageFailed = false;
  bool _disposed = false;
  int _generation = 0;

  List<T> get items => List.unmodifiable(_items);
  int? get total => _total;
  Object? get error => _error;
  bool get isLoading => _loading;
  bool get hasMore => _hasMore;
  bool get started => _started;

  /// True when [error] came from [reload] or [refresh] rather than [loadMore].
  bool get firstPageFailed => _firstPageFailed;

  /// Drops the rows and loads the first page. Call after a filter or team change.
  Future<void> reload() {
    _items = [];
    _total = null;
    _hasMore = true;
    return _load(first: true);
  }

  /// Loads the first page again, keeping the rows until it arrives.
  Future<void> refresh() => _load(first: true);

  Future<void> loadMore() async {
    if (!_started || _loading || !_hasMore || _error != null) return;
    await _load(first: false);
  }

  Future<void> retry() => _load(first: _firstPageFailed || _items.isEmpty);

  /// Fetches the loaded rows again in place, for a list that keeps itself
  /// current. A failure leaves the rows as they are.
  Future<void> poll() async {
    const serverMaximum = 500;
    final loaded = _items.length;
    if (!_started || _loading || _error != null || loaded > serverMaximum) {
      return;
    }
    final generation = _generation;
    final PageResult<T> page;
    try {
      page = await _fetch(0, loaded < pageSize ? pageSize : loaded);
    } catch (error) {
      debugPrint('Background refresh failed: $error');
      return;
    }
    if (_isStale(generation) || _loading || _items.length != loaded) return;
    _items = [...page.items];
    _total = page.total;
    _hasMore = page.total != null && _items.length < page.total!;
    notifyListeners();
  }

  Future<void> _load({required bool first}) async {
    final generation = first ? ++_generation : _generation;
    _started = true;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final page = await _fetch(first ? 0 : _items.length, pageSize);
      if (_isStale(generation)) return;
      _items = first ? [...page.items] : [..._items, ...page.items];
      _total = page.total;
      _hasMore =
          page.items.isNotEmpty &&
          (page.total == null
              ? page.items.length >= pageSize
              : _items.length < page.total!);
    } catch (error) {
      if (_isStale(generation)) return;
      _error = error;
      _firstPageFailed = first;
    }
    _loading = false;
    notifyListeners();
  }

  bool _isStale(int generation) => _disposed || generation != _generation;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Infinite list over a [PagedListController], with pull to refresh. Reloads by
/// itself when the user or the active team changes.
class PagedListView<T> extends ConsumerStatefulWidget {
  const PagedListView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    this.emptyTitle = 'Nothing here yet',
    this.emptySubtitle,
    this.emptyIcon = Icons.inbox_outlined,
    this.padding = const EdgeInsets.all(16),
    this.onRefresh,
  });

  final PagedListController<T> controller;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// English source strings; translated here.
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData emptyIcon;
  final EdgeInsetsGeometry padding;

  /// Called on pull to refresh, for figures shown beside the list.
  final VoidCallback? onRefresh;

  @override
  ConsumerState<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends ConsumerState<PagedListView<T>> {
  @override
  void initState() {
    super.initState();
    _startIfNeeded();
  }

  @override
  void didUpdateWidget(PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _startIfNeeded();
  }

  void _startIfNeeded() {
    final controller = widget.controller;
    _afterFrame(() {
      if (!controller.started) controller.reload();
    });
  }

  void _afterFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => widget.controller.reload());
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        return RefreshIndicator(
          onRefresh: () {
            widget.onRefresh?.call();
            return controller.refresh();
          },
          child: controller.items.isEmpty
              ? _placeholder(context)
              : _list(context),
        );
      },
    );
  }

  Widget _errorBanner(BuildContext context) => ErrorBanner(
    message: context.t(errorMessage(widget.controller.error!)),
    onRetry: widget.controller.retry,
  );

  Widget _placeholder(BuildContext context) {
    final controller = widget.controller;
    if (controller.error != null) {
      return ScrollableFill(child: _errorBanner(context));
    }
    if (controller.isLoading || !controller.started) {
      return const AppLoadingIndicator();
    }
    return ScrollableFill(
      child: EmptyState(
        icon: widget.emptyIcon,
        title: context.t(widget.emptyTitle),
        subtitle: widget.emptySubtitle == null
            ? null
            : context.t(widget.emptySubtitle!),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final controller = widget.controller;
    final items = controller.items;
    final refreshFailed =
        controller.error != null && controller.firstPageFailed;
    final header = refreshFailed ? 1 : 0;
    final footer =
        !refreshFailed && (controller.hasMore || controller.error != null)
        ? 1
        : 0;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: widget.padding,
      itemCount: header + items.length + footer,
      itemBuilder: (context, index) {
        if (index < header) return _errorBanner(context);
        if (index - header < items.length) {
          return widget.itemBuilder(context, items[index - header]);
        }
        if (controller.error != null) return _errorBanner(context);
        _afterFrame(controller.loadMore);
        return const Padding(
          padding: EdgeInsets.all(16),
          child: AppLoadingIndicator(),
        );
      },
    );
  }
}
