import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

typedef RecordFetcher<T> = Future<PageResult<T>> Function(
  String search,
  int skip,
  int limit,
);

/// Chooses one record from a paged list. [title] is an English source string.
Future<T?> pickRecord<T>(
  BuildContext context, {
  required String title,
  required RecordFetcher<T> fetch,
  required String Function(T) label,
  String? Function(T)? detail,
  bool searchable = true,
}) => openPage<T>(
  context,
  _RecordPicker<T>(
    title: title,
    fetch: fetch,
    label: label,
    detail: detail,
    searchable: searchable,
  ),
);

class _RecordPicker<T> extends StatefulWidget {
  const _RecordPicker({
    required this.title,
    required this.fetch,
    required this.label,
    required this.detail,
    required this.searchable,
  });

  final String title;
  final RecordFetcher<T> fetch;
  final String Function(T) label;
  final String? Function(T)? detail;
  final bool searchable;

  @override
  State<_RecordPicker<T>> createState() => _RecordPickerState<T>();
}

class _RecordPickerState<T> extends State<_RecordPicker<T>> {
  String _search = '';
  late final _list = PagedListController<T>(
    (skip, limit) => widget.fetch(_search, skip, limit),
  );

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t(widget.title))),
    body: Column(
      children: [
        if (widget.searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SearchField(
              onChanged: (value) {
                _search = value;
                _list.reload();
              },
            ),
          ),
        Expanded(
          child: PagedListView<T>(
            controller: _list,
            emptyTitle: 'No results',
            itemBuilder: (context, item) {
              final detail = widget.detail?.call(item);
              return Card(
                child: ListTile(
                  title: Text(widget.label(item)),
                  subtitle: detail == null ? null : Text(detail),
                  onTap: () => Navigator.pop(context, item),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
