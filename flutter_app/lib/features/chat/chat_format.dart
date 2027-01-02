import 'dart:math';

import 'package:intl/intl.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/features/calls/call_state.dart';

/// 1s, 2s, 4s and so on, never more than 30s.
Duration reconnectDelay(int attempt) =>
    Duration(seconds: min(30, 1 << min(max(attempt, 0), 5)));

/// A random UUID v4: the server stores a message once per id.
String newClientMsgId([Random? random]) {
  final source = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => source.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Today" and "Yesterday" are English sources for `context.t`.
String chatDayLabel(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  if (isSameDay(day, today)) return 'Today';
  if (isSameDay(day, DateTime(today.year, today.month, today.day - 1))) {
    return 'Yesterday';
  }
  return DateFormat(day.year == today.year ? 'EEE, d MMM' : 'd MMM yyyy')
      .format(day);
}

String chatTimeLabel(DateTime time) => DateFormat('h:mm a').format(time);

/// The stamp beside a conversation in the list.
String chatListTimeLabel(DateTime time, {DateTime? now}) {
  final today = now ?? DateTime.now();
  if (isSameDay(time, today)) return chatTimeLabel(time);
  final label = chatDayLabel(time, now: today);
  return label == 'Yesterday' ? label : DateFormat('d MMM').format(time);
}

/// English sources for `context.t`.
String chatRoleLabel(String? role) => switch (role) {
  'sales' => 'Sales',
  'manager' => 'Manager',
  'md' => 'MD',
  'admin' => 'Admin',
  'purchase' => 'Purchase',
  _ => role ?? '',
};

String chatAttachmentLabel(String category) => switch (category) {
  'image' => 'Photo',
  'video' => 'Video',
  'audio' => 'Audio',
  _ => 'File',
};

/// How a finished call reads in the history.
({String text, String? duration, bool missed, bool outgoing}) chatCallLabel(
  ChatCall call,
  int myId,
) {
  final outgoing = call.callerId == myId;
  if (call.status == 'completed') {
    final seconds = call.durationS;
    return (
      text: outgoing ? 'Outgoing voice call' : 'Incoming voice call',
      duration: seconds == null ? null : formatCallDuration(seconds),
      missed: false,
      outgoing: outgoing,
    );
  }
  const notReached = {'missed', 'unavailable', 'busy', 'cancelled'};
  if (!outgoing && notReached.contains(call.status)) {
    return (
      text: 'Missed voice call',
      duration: null,
      missed: true,
      outgoing: outgoing,
    );
  }
  return (
    text: switch (call.status) {
      'missed' => 'No answer',
      'unavailable' => 'Not available',
      'busy' => 'Busy',
      'cancelled' => 'Cancelled call',
      'declined' => outgoing ? 'Call declined' : 'Declined call',
      'failed' => "Call couldn't connect",
      'interrupted' => 'Call ended',
      _ => 'Voice call',
    },
    duration: null,
    missed: false,
    outgoing: outgoing,
  );
}

const _extensionCategory = {
  '.jpg': 'image',
  '.jpeg': 'image',
  '.png': 'image',
  '.gif': 'image',
  '.webp': 'image',
  '.mp4': 'video',
  '.m4v': 'video',
  '.mov': 'video',
  '.webm': 'video',
  '.mp3': 'audio',
  '.m4a': 'audio',
  '.ogg': 'audio',
  '.oga': 'audio',
  '.opus': 'audio',
  '.weba': 'audio',
  '.wav': 'audio',
};

String chatExtension(String name) {
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(dot).toLowerCase() : '';
}

String chatFileCategory(String name) =>
    _extensionCategory[chatExtension(name)] ?? 'file';

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  final mb = bytes / (1024 * 1024);
  return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
}

/// Maximum size in bytes for a file with [name].
int chatFileLimit(String name, ChatFileLimits limits) {
  final category = chatFileCategory(name);
  return category == 'video' || category == 'audio'
      ? limits.maxMediaBytes
      : limits.maxDocBytes;
}

/// Why a picked file cannot be sent (an English source), or null. The server
/// checks again.
String? chatFileProblem(String name, int size, ChatFileLimits limits) {
  if (!limits.accept.contains(chatExtension(name))) {
    return "This file type can't be sent";
  }
  if (size <= 0) return 'File is empty';
  return size > chatFileLimit(name, limits) ? 'File is too large' : null;
}
