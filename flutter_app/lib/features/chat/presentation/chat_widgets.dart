import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';
import 'package:url_launcher/url_launcher.dart';

/// Returns null when the person cancels.
typedef ChatFilePicker = Future<ChatUpload?> Function();

typedef ChatUrlOpener = Future<bool> Function(Uri url);

final chatUrlOpenerProvider = Provider<ChatUrlOpener>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// Shows [builder] once chat is usable, otherwise why it is not.
class ChatGate extends StatelessWidget {
  const ChatGate({super.key, required this.service, required this.builder});

  final ChatService service;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) => switch (service.availability) {
      ChatAvailability.loading => const AppLoadingIndicator(),
      ChatAvailability.ready => builder(context),
      ChatAvailability.failed => ScrollableFill(
        child: ErrorBanner(
          message: context.t(errorMessage(service.loadError!)),
          onRetry: service.retryLoad,
        ),
      ),
      ChatAvailability.unavailable => ScrollableFill(
        child: EmptyState(
          icon: Icons.forum_outlined,
          title: context.t('Chat is not available'),
          subtitle: context.t(
            'Chat is available to company users when it has been turned on for your workspace.',
          ),
        ),
      ),
    },
  );
}

/// A one line notice above chat content, optionally with a retry.
class ChatNotice extends StatelessWidget {
  const ChatNotice({super.key, required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: context.desk.surfaceElevated,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Icon(Icons.wifi_off, size: 14, color: context.desk.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(context.t('Retry'))),
        ],
      ),
    ),
  );
}

/// The live-connection and catch-up notice for a ready service.
class ChatConnectionNotice extends StatelessWidget {
  const ChatConnectionNotice({super.key, required this.service});

  final ChatService service;

  @override
  Widget build(BuildContext context) {
    if (service.syncFailed) {
      return ChatNotice(
        text: context.t('Could not check for new messages.'),
        onRetry: service.reconcile,
      );
    }
    if (service.updatesPaused) {
      return ChatNotice(
        text: context.t(
          'Live updates paused — messages refresh every few seconds.',
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.name,
    this.group = false,
    this.online = false,
    this.inactive = false,
    this.radius = 20,
  });

  final String name;
  final bool group;
  final bool online;
  final bool inactive;
  final double radius;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.first.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      CircleAvatar(
        radius: radius,
        backgroundColor: inactive
            ? context.desk.surfaceElevated
            : context.desk.accentSubtle,
        foregroundColor: inactive
            ? context.desk.textMuted
            : context.desk.accent,
        child: group
            ? Icon(Icons.groups_outlined, size: radius)
            : Text(
                _initials,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
      ),
      if (online)
        Positioned(
          right: 0,
          bottom: 0,
          child: Semantics(
            label: context.t('Online'),
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.desk.success,
                border: Border.all(color: context.desk.surface, width: 2),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The second line under a person: role, team, and whether they are online.
String chatPersonSubtitle(
  BuildContext context,
  ChatPerson person, {
  bool online = false,
}) => [
  context.t(chatRoleLabel(person.role)),
  person.team ?? '',
  if (online) context.t('Online'),
].where((part) => part.isNotEmpty).join(' · ');
