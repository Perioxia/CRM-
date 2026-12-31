import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

typedef PickerFetch<T> = Future<CatalogPage<T>> Function(
  String search,
  int skip,
  int limit,
);

/// Full-screen search-and-pick over a paged endpoint. Pops the chosen item.
Future<T?> pickFrom<T>(
  BuildContext context, {
  required String title,
  required PickerFetch<T> fetch,
  required String Function(T item) label,
  String Function(T item)? detail,
}) => Navigator.of(context).push<T>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _PickerScreen<T>(
      title: title,
      fetch: fetch,
      label: label,
      detail: detail,
    ),
  ),
);

class _PickerScreen<T> extends StatefulWidget {
  const _PickerScreen({
    required this.title,
    required this.fetch,
    required this.label,
    this.detail,
  });

  final String title;
  final PickerFetch<T> fetch;
  final String Function(T item) label;
  final String Function(T item)? detail;

  @override
  State<_PickerScreen<T>> createState() => _PickerScreenState<T>();
}

class _PickerScreenState<T> extends State<_PickerScreen<T>> {
  String _search = '';
  late final _controller = PagedListController<T>(
    (skip, limit) => widget.fetch(_search, skip, limit),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t(widget.title))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SearchField(
              onChanged: (value) {
                _search = value;
                _controller.reload();
              },
            ),
          ),
          Expanded(
            child: PagedListView<T>(
              controller: _controller,
              emptyTitle: 'No matches',
              itemBuilder: (context, item) => ListTile(
                title: Text(widget.label(item)),
                subtitle: widget.detail == null
                    ? null
                    : Text(widget.detail!(item)),
                onTap: () => Navigator.pop(context, item),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
