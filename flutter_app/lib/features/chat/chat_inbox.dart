import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';

const _pageSize = 50;
const _maxPage = 100;

/// The conversation list, kept current by the chat connection.
class ChatInbox extends ChangeNotifier {
  ChatInbox(this._service, this._repo) {
    _events = _service.events.listen((_) => _scheduleRefresh());
    _presenceTick = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshPresence(),
    );
    load();
  }

  final ChatService _service;
  final ChatRepository _repo;

  List<ChatConversation> items = const [];
  int total = 0;
  bool loading = false;
  bool loaded = false;
  Object? error;
  bool loadingMore = false;
  Object? moreError;
  Set<int> online = const {};

  late final StreamSubscription<ChatEvent> _events;
  late final Timer _presenceTick;
  Timer? _refresh;
  int _generation = 0;
  bool _disposed = false;

  bool get hasMore => items.length < total;

  /// The server pages direct chats only; team rooms all come first.
  int get _directCount => items.where((c) => !c.isTeam).length;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _scheduleRefresh() {
    _refresh?.cancel();
    if (!_service.foreground) return;
    _refresh = Timer(const Duration(milliseconds: 300), load);
  }

  /// Loads as many conversations as are already shown.
  Future<void> load() async {
    final generation = ++_generation;
    final wanted = _directCount;
    loading = true;
    if (hasListeners) notifyListeners();
    try {
      final first = await _repo.conversations(
        limit: wanted.clamp(_pageSize, _maxPage),
      );
      final found = [...first.items];
      var count = first.total;
      while (found.where((c) => !c.isTeam).length < wanted &&
          found.length < count) {
        final next = await _repo.conversations(
          skip: found.where((c) => !c.isTeam).length,
          limit: _maxPage,
        );
        if (next.items.isEmpty) break;
        found.addAll(next.items);
        count = next.total;
      }
      if (_disposed || generation != _generation) return;
      items = found;
      total = count;
      loaded = true;
      error = null;
    } catch (e) {
      if (_disposed || generation != _generation) return;
      error = e;
    }
    loading = false;
    _notify();
    refreshPresence();
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore || moreError != null) return;
    final generation = _generation;
    loadingMore = true;
    _notify();
    try {
      final page = await _repo.conversations(skip: _directCount);
      if (_disposed) return;
      if (generation == _generation) {
        final known = {for (final c in items) c.id};
        final added = page.items.where((c) => !known.contains(c.id)).toList();
        items = [...items, ...added];
        total = added.isEmpty ? items.length : page.total;
      }
    } catch (e) {
      if (_disposed) return;
      moreError = e;
    }
    loadingMore = false;
    _notify();
  }

  Future<void> retryMore() {
    moreError = null;
    return loadMore();
  }

  Future<void> refreshPresence() async {
    final ids = <int>{
      for (final chat in items) ...[
        if (chat.otherUser != null) chat.otherUser!.id,
        for (final member in chat.members) member.id,
      ],
    };
    if (ids.isEmpty || !_service.foreground) return;
    Set<int> found;
    try {
      found = await _repo.presence(ids.take(200));
    } catch (_) {
      // Unknown presence is shown as nobody online.
      found = const {};
    }
    if (_disposed || setEquals(found, online)) return;
    online = found;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _events.cancel();
    _presenceTick.cancel();
    _refresh?.cancel();
    super.dispose();
  }
}
