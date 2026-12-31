import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

/// Hands out one completer per request so the test decides the order of answers.
class _Server {
  final requests = <({int skip, Completer<PageResult<String>> reply})>[];

  Future<PageResult<String>> fetch(int skip, int limit) {
    final reply = Completer<PageResult<String>>();
    requests.add((skip: skip, reply: reply));
    return reply.future;
  }

  void answer(int index, List<String> items, {int? total}) =>
      requests[index].reply.complete((items: items, total: total));

  void fail(int index) => requests[index].reply.completeError(Exception('x'));
}

List<String> _rows(int from, int count) => [
  for (var i = from; i < from + count; i++) 'row $i',
];

void main() {
  test('loads page by page until the total is reached', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch, pageSize: 2);
    final first = list.reload();
    server.answer(0, _rows(0, 2), total: 3);
    await first;
    expect(list.hasMore, isTrue);

    final second = list.loadMore();
    unawaited(list.loadMore());
    expect(server.requests, hasLength(2));
    expect(server.requests[1].skip, 2);
    server.answer(1, _rows(2, 1), total: 3);
    await second;
    expect(list.items, _rows(0, 3));
    expect(list.hasMore, isFalse);
  });

  test('without a total a short page is the end', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch, pageSize: 2);
    final load = list.reload();
    server.answer(0, _rows(0, 1));
    await load;
    expect(list.hasMore, isFalse);
  });

  test('an answer for an old filter is ignored', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch, pageSize: 2);
    final old = list.reload();
    final current = list.reload();
    server.answer(1, ['new'], total: 1);
    await current;
    server.answer(0, ['old'], total: 9);
    await old;
    expect(list.items, ['new']);
    expect(list.total, 1);
    expect(list.isLoading, isFalse);
  });

  test('an old next page does not append after a reload', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch, pageSize: 2);
    final first = list.reload();
    server.answer(0, _rows(0, 2), total: 9);
    await first;
    final next = list.loadMore();
    final reload = list.reload();
    server.fail(1);
    await next;
    expect(list.error, isNull);
    expect(list.isLoading, isTrue);
    server.answer(2, ['fresh'], total: 1);
    await reload;
    expect(list.items, ['fresh']);
  });

  test('a later page error keeps the rows and can be retried', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch, pageSize: 2);
    final first = list.reload();
    server.answer(0, _rows(0, 2), total: 4);
    await first;
    final next = list.loadMore();
    server.fail(1);
    await next;
    expect(list.items, _rows(0, 2));
    expect(list.error, isNotNull);
    await list.loadMore();
    expect(server.requests, hasLength(2));

    final retry = list.retry();
    expect(server.requests[2].skip, 2);
    server.answer(2, _rows(2, 2), total: 4);
    await retry;
    expect(list.items, _rows(0, 4));
    expect(list.error, isNull);
  });

  test('a failed refresh keeps the rows and retries the first page', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch, pageSize: 2);
    final first = list.reload();
    server.answer(0, _rows(0, 2), total: 4);
    await first;
    final refresh = list.refresh();
    server.fail(1);
    await refresh;
    expect(list.items, _rows(0, 2));
    expect(list.firstPageFailed, isTrue);
    unawaited(list.retry());
    expect(server.requests[2].skip, 0);
  });

  test('an answer after dispose is dropped', () async {
    final server = _Server();
    final list = PagedListController<String>(server.fetch);
    final load = list.reload();
    list.dispose();
    server.answer(0, ['late']);
    await load;
  });

  testWidgets('the view loads, pages, reports errors and follows the scope', (
    tester,
  ) async {
    var fail = false;
    var calls = 0;
    final list = PagedListController<String>((skip, limit) async {
      calls++;
      if (fail) throw Exception('down');
      return (items: _rows(skip, skip == 0 ? limit : 5), total: limit + 5);
    }, pageSize: 20);
    addTearDown(list.dispose);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: PagedListView<String>(
              controller: list,
              itemBuilder: (_, row) => ListTile(title: Text(row)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsOneWidget);
    expect(calls, 1);

    await tester.scrollUntilVisible(find.text('row 24'), 400);
    await tester.pumpAndSettle();
    expect(list.items, hasLength(25));
    expect(calls, 2);

    fail = true;
    container.read(dataScopeProvider.notifier).reset();
    await tester.pumpAndSettle();
    expect(list.items, isEmpty);
    expect(find.text('Retry'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('row 0'), findsOneWidget);
  });
}
