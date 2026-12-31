import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';

const _page = 50;

/// One open conversation: its history, catch-up, read state and presence.
class ChatThread extends ChangeNotifier {
  ChatThread(this._service, this._repo, this.conversationId) {
    _events = _service.events.listen(_onEvent);
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _onTick());
    load();
  }

  final ChatService _service;
  final ChatRepository _repo;
  final int conversationId;

  ChatConversation? conversation;
  bool loading = false;
  Object? error;

  /// The newest fetch failed; it is tried again on the next tick.
  Object? refreshError;
  bool hasMoreBefore = false;
  bool loadingOlder = false;
  Object? olderError;
  int otherLastRead = 0;
  Set<int> online = const {};

  /// The conversation was removed from this user, e.g. they left the team.
  bool gone = false;

  /// Newest message number of the first page; fixes where the list is anchored.
  int? anchorSeq;

  final _bySeq = <int, ChatMessage>{};
  final _brokenAsked = <int>{};
  late final StreamSubscription<ChatEvent> _events;
  late final Timer _tick;
  int _syncedSeq = 0;
  int _readSent = 0;
  int _ticks = 0;
  bool _ready = false;
  bool _fetching = false;
  bool _fetchAgain = false;
  bool _readFailed = false;
  bool _disposed = false;

  bool get ready => _ready;

  /// Confirmed messages, oldest first. Numbers are gap free per conversation.
  List<ChatMessage> get messages =>
      (_bySeq.keys.toList()..sort()).map((seq) => _bySeq[seq]!).toList();

  int get _lastSeq => _bySeq.keys.fold(0, max);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    if (hasListeners) notifyListeners();
    try {
      final summary = await _repo.conversation(conversationId);
      if (_disposed) return;
      _apply(summary);
      _readSent = max(_readSent, summary.lastReadSeq);
      final page = await _repo.messages(conversationId);
      if (_disposed) return;
      _merge(page.items);
      hasMoreBefore = page.hasMoreBefore;
      if (page.items.isNotEmpty) {
        _syncedSeq = max(_syncedSeq, page.items.last.seq);
      }
      anchorSeq = _syncedSeq;
      _ready = true;
    } catch (e) {
      if (_disposed) return;
      error = e;
    }
    loading = false;
    _notify();
    if (_ready) {
      refreshPresence();
      if (_fetchAgain) fetchNew();
    }
  }

  void _apply(ChatConversation summary) {
    conversation = summary;
    otherLastRead = max(otherLastRead, summary.otherLastReadSeq);
  }

  void _merge(List<ChatMessage> items) {
    for (final message in items) {
      _bySeq[message.seq] = message;
    }
    _service.confirm(conversationId, items.map((m) => m.clientMsgId));
  }

  /// Everything after the last number known to be complete.
  Future<void> fetchNew() async {
    if (!_ready || _fetching) {
      _fetchAgain = true;
      return;
    }
    _fetching = true;
    try {
      do {
        _fetchAgain = false;
        while (true) {
          final page = await _repo.messages(
            conversationId,
            afterSeq: _syncedSeq,
          );
          if (_disposed) return;
          if (page.items.isEmpty) break;
          _merge(page.items);
          _syncedSeq = page.items.last.seq;
          _notify();
          if (page.items.length < _page) break;
        }
      } while (_fetchAgain);
      if (refreshError != null) {
        refreshError = null;
        _notify();
      }
    } catch (e) {
      if (_disposed) return;
      _fail(e);
    } finally {
      _fetching = false;
    }
  }

  void _fail(Object e) {
    if (e is DioException && e.response?.statusCode == 404) {
      gone = true;
    } else {
      refreshError = e;
    }
    _notify();
  }

  Future<void> loadOlder() async {
    if (!_ready || loadingOlder || !hasMoreBefore || _bySeq.isEmpty) return;
    loadingOlder = true;
    olderError = null;
    _notify();
    try {
      final page = await _repo.messages(
        conversationId,
        beforeSeq: _bySeq.keys.reduce(min),
      );
      if (_disposed) return;
      _merge(page.items);
      hasMoreBefore = page.hasMoreBefore;
    } catch (e) {
      if (_disposed) return;
      olderError = e;
    }
    loadingOlder = false;
    _notify();
  }

  /// Call only while the newest message is on screen.
  Future<void> markRead() async {
    final seq = _lastSeq;
    if (!_ready || !_service.foreground || seq <= _readSent) return;
    _readSent = seq;
    try {
      await _repo.markRead(conversationId, seq);
      _readFailed = false;
      _service.requestReconcile();
    } catch (_) {
      _readSent = 0;
      _readFailed = true;
    }
  }

  Future<void> _refreshSummary() async {
    try {
      final summary = await _repo.conversation(conversationId);
      if (_disposed) return;
      _apply(summary);
      _notify();
    } catch (e) {
      if (_disposed) return;
      _fail(e);
    }
  }

  void _onEvent(ChatEvent event) {
    switch (event) {
      case ChatIncoming(conversationId: final id) when id == conversationId:
        fetchNew();
      case ChatDelivered(:final message, conversationId: final id)
          when id == conversationId:
        _bySeq[message.seq] = message;
        _readSent = max(_readSent, message.seq);
        if (message.seq == _syncedSeq + 1) {
          _syncedSeq = message.seq;
        } else if (message.seq > _syncedSeq + 1) {
          // The other side posted in between; fetch what was skipped.
          fetchNew();
        }
        _notify();
      case ChatReadReceipt(conversationId: final id, :final userId, :final seq)
          when id == conversationId && userId != _service.myId:
        otherLastRead = max(otherLastRead, seq);
        _notify();
      case ChatSynced(:final state) when _ready:
        final lastSeq = state.lastSeqs[conversationId];
        if (lastSeq != null && lastSeq > _syncedSeq) fetchNew();
        // Also catches read receipts, deactivation and lost access.
        _refreshSummary();
      default:
        break;
    }
  }

  void _onTick() {
    _ticks++;
    if (!_ready || !_service.foreground || gone) return;
    if (!_service.live || refreshError != null) fetchNew();
    if (_readFailed) markRead();
    if (_ticks % 6 == 0) {
      refreshPresence();
      _refreshExpiringLinks();
    }
  }

  Future<void> refreshPresence() async {
    final chat = conversation;
    if (chat == null) return;
    final ids = [
      if (chat.otherUser != null) chat.otherUser!.id,
      for (final member in chat.members.take(200)) member.id,
    ];
    if (ids.isEmpty) return;
    Set<int> found;
    try {
      found = await _repo.presence(ids);
    } catch (_) {
      // Unknown presence is shown as nobody online.
      found = const {};
    }
    if (_disposed || setEquals(found, online)) return;
    online = found;
    _notify();
  }

  void _refreshExpiringLinks() {
    final soon = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 120;
    _refreshLinks([
      for (final message in _bySeq.values)
        if (message.attachment
            case ChatAttachment(:final id?, :final urlExpiresAt?)
            when urlExpiresAt < soon)
          id,
    ]);
  }

  /// The download link for [attachment], renewed first if it has run out.
  Future<String?> freshUrl(ChatAttachment attachment) async {
    final id = attachment.id;
    final expires = attachment.urlExpiresAt;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (id == null || expires == null || expires > now + 10) {
      return attachment.url;
    }
    await _refreshLinks([id]);
    for (final message in _bySeq.values) {
      if (message.attachment?.id == id) return message.attachment!.url;
    }
    return null;
  }

  /// A download link that did not load is renewed once.
  void onBrokenAttachment(int id) {
    if (_brokenAsked.add(id)) _refreshLinks([id]);
  }

  Future<void> _refreshLinks(List<int> ids) async {
    if (ids.isEmpty) return;
    try {
      final links = await _repo.attachmentLinks(ids.take(100).toList());
      if (_disposed) return;
      for (final message in _bySeq.values.toList()) {
        final attachment = message.attachment;
        final link = links[attachment?.id];
        if (attachment != null && link != null) {
          _bySeq[message.seq] = message.withAttachment(
            attachment.withLink(link.url, link.expiresAt),
          );
        }
      }
      _notify();
    } catch (e) {
      if (_disposed) return;
      _fail(e);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _events.cancel();
    _tick.cancel();
    super.dispose();
  }
}
