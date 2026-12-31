import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/calls/call_controller.dart';
import 'package:perioxia_crm/features/calls/call_state.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';

/// Wraps the whole app, so a call shows over every screen. It also connects
/// chat for a company user, which is what lets a call come in.
class CallHost extends ConsumerWidget {
  const CallHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companyUser = ref.watch(
      authProvider.select(
        (auth) =>
            auth.status == AuthStatus.authenticated &&
            auth.user?.companyId != null,
      ),
    );
    final controller = companyUser ? ref.watch(callControllerProvider) : null;
    return ListenableBuilder(
      listenable: Listenable.merge([?controller]),
      builder: (context, _) {
        final phase = controller?.call.phase ?? CallPhase.idle;
        final bar = controller == null
            ? null
            : switch (phase) {
                CallPhase.outgoing ||
                CallPhase.connecting ||
                CallPhase.active => _CallBar(controller: controller),
                CallPhase.ended => _EndedBar(controller: controller),
                _ => null,
              };
        final media = MediaQuery.of(context);
        // The shape stays the same with and without a call, so the screens
        // underneath keep their state.
        return Stack(
          fit: StackFit.expand,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bar ?? const SizedBox.shrink(),
                Expanded(
                  child: MediaQuery(
                    data: bar == null
                        ? media
                        : media.removePadding(removeTop: true),
                    child: child,
                  ),
                ),
              ],
            ),
            if (controller != null && phase == CallPhase.incoming)
              _IncomingCall(controller: controller),
          ],
        );
      },
    );
  }
}

class _IncomingCall extends StatelessWidget {
  const _IncomingCall({required this.controller});

  final CallController controller;

  @override
  Widget build(BuildContext context) {
    final name = controller.call.peerName ?? context.t('Unknown');
    return Material(
      color: context.desk.textPrimary.withValues(alpha: 0.4),
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            liveRegion: true,
            label: '${context.t('Incoming voice call')}: $name',
            child: Card(
              margin: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ChatAvatar(name: name, radius: 28),
                    const SizedBox(height: 8),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      context.t('Incoming voice call'),
                      style: TextStyle(color: context.desk.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _CallButton(
                            icon: Icons.call_end,
                            label: 'Decline',
                            fill: context.desk.error,
                            onPressed: controller.decline,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _CallButton(
                            icon: Icons.call,
                            label: 'Accept',
                            fill: context.desk.success,
                            onPressed: controller.accept,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CallBar extends StatelessWidget {
  const _CallBar({required this.controller});

  final CallController controller;

  @override
  Widget build(BuildContext context) {
    final call = controller.call;
    final name = call.peerName ?? context.t('Unknown');
    return Material(
      color: context.desk.surfaceElevated,
      child: SafeArea(
        bottom: false,
        child: Semantics(
          container: true,
          label: context.t('Voice call'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ChatAvatar(name: name, radius: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Status(call: call),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (call.phase == CallPhase.active) ...[
                      Expanded(
                        child: _CallButton(
                          icon: controller.muted ? Icons.mic_off : Icons.mic,
                          label: controller.muted ? 'Unmute' : 'Mute',
                          selected: controller.muted,
                          onPressed: controller.toggleMute,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CallButton(
                          icon: Icons.volume_up,
                          label: 'Speaker',
                          selected: controller.speaker,
                          onPressed: controller.toggleSpeaker,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _CallButton(
                        icon: Icons.call_end,
                        label: call.phase == CallPhase.outgoing
                            ? 'Cancel'
                            : 'Hang up',
                        fill: context.desk.error,
                        onPressed: controller.hangUp,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Calling…", "Connecting…", or how long the call has run.
class _Status extends StatefulWidget {
  const _Status({required this.call});

  final CallState call;

  @override
  State<_Status> createState() => _StatusState();
}

class _StatusState extends State<_Status> {
  Timer? _second;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(_Status old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    if (widget.call.phase != CallPhase.active) {
      _second?.cancel();
      _second = null;
    } else {
      _second ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _second?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    final started = call.startedAt;
    final text = switch (call.phase) {
      CallPhase.outgoing => context.t('Calling…'),
      CallPhase.connecting => context.t('Connecting…'),
      _ when call.reconnecting => context.t('Reconnecting…'),
      _ => formatCallDuration(
        started == null ? 0 : DateTime.now().difference(started).inSeconds,
      ),
    };
    return Text(
      text,
      style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
    );
  }
}

class _EndedBar extends StatelessWidget {
  const _EndedBar({required this.controller});

  final CallController controller;

  @override
  Widget build(BuildContext context) {
    final call = controller.call;
    final started = call.startedAt;
    final ended = call.endedAt;
    final duration =
        call.reason == 'completed' && started != null && ended != null
        ? ' · ${formatCallDuration(ended.difference(started).inSeconds)}'
        : '';
    final message = context.t(
      callEndedMessage(call.reason, caller: call.caller),
    );
    return Material(
      color: context.desk.surfaceElevated,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(Icons.call_end, size: 16, color: context.desk.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '$message$duration',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
              if (call.reason == 'mic_blocked')
                TextButton(
                  onPressed: controller.openSettings,
                  child: Text(context.t('Open settings')),
                ),
              TextButton(
                onPressed: controller.dismissEnded,
                child: Text(context.t('Close')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A labelled button: the call controls sit above the navigator, where there is
/// no room for tooltips.
class _CallButton extends StatelessWidget {
  const _CallButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.fill,
    this.selected = false,
  });

  final IconData icon;

  /// English source string.
  final String label;
  final VoidCallback onPressed;
  final Color? fill;
  final bool selected;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor:
          fill ?? (selected ? context.desk.accent : context.desk.surface),
      foregroundColor: fill != null || selected
          ? context.desk.textInverse
          : context.desk.textPrimary,
      minimumSize: const Size(48, 52),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20),
        Text(
          context.t(label),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    ),
  );
}
