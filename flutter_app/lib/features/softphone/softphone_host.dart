import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/softphone/softphone_controller.dart';

/// Sits above the navigator so a call can be answered and ended from any
/// screen. Nothing here may need an Overlay, so no tooltips.
class SoftphoneHost extends ConsumerStatefulWidget {
  const SoftphoneHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SoftphoneHost> createState() => _SoftphoneHostState();
}

class _SoftphoneHostState extends ConsumerState<SoftphoneHost> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(ref.read(softphoneProvider.notifier).refresh()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(softphoneProvider);
    final showBar =
        phone.enabled &&
        (phone.status != CallStatus.idle || phone.error.isNotEmpty);
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          width: 1,
          height: 1,
          child: ExcludeSemantics(child: phone.view ?? const SizedBox()),
        ),
        Positioned.fill(
          child: Column(
            children: [
              if (showBar) const SoftphoneBar() else const SizedBox.shrink(),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: showBar,
                  child: widget.child,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SoftphoneBar extends ConsumerWidget {
  const SoftphoneBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(softphoneProvider);
    final controller = ref.read(softphoneProvider.notifier);
    final desk = context.desk;
    final status = switch (phone.status) {
      CallStatus.connecting => context.t('Connecting…'),
      CallStatus.ringing => context.t('Ringing…'),
      CallStatus.open => '${context.t('On call')} · ${phone.elapsed}',
      CallStatus.incoming => context.t('Incoming call'),
      CallStatus.idle => '',
    };
    final error = phone.error.isEmpty ? null : context.t(phone.error);

    Widget button(
      String label,
      IconData icon,
      VoidCallback onPressed, {
      Color? color,
    }) {
      final style = color == null
          ? OutlinedButton.styleFrom(minimumSize: const Size(64, 48))
          : FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
              backgroundColor: color,
              foregroundColor: desk.textInverse,
            );
      final text = Text(context.t(label));
      return color == null
          ? OutlinedButton.icon(
              style: style,
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: text,
            )
          : FilledButton.icon(
              style: style,
              onPressed: onPressed,
              icon: Icon(icon, size: 18),
              label: text,
            );
    }

    return Material(
      color: desk.surface,
      elevation: 4,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: phone.status == CallStatus.idle
                ? [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${context.t('Softphone')}: $error',
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: desk.warning),
                          ),
                        ),
                        TextButton(
                          onPressed: controller.dismissError,
                          child: Text(context.t('Dismiss')),
                        ),
                      ],
                    ),
                  ]
                : [
                    Text(
                      context.t(phone.remoteLabel),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(status, style: TextStyle(color: desk.textSecondary)),
                    if (error != null)
                      Text(
                        error,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: desk.error),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: phone.status == CallStatus.incoming
                          ? [
                              button(
                                'Accept',
                                Icons.call,
                                () => unawaited(controller.accept()),
                                color: desk.success,
                              ),
                              button(
                                'Decline',
                                Icons.call_end,
                                () => unawaited(controller.decline()),
                                color: desk.error,
                              ),
                            ]
                          : [
                              if (phone.status == CallStatus.open)
                                button(
                                  phone.muted ? 'Unmute' : 'Mute',
                                  phone.muted ? Icons.mic_off : Icons.mic,
                                  () => unawaited(controller.toggleMute()),
                                ),
                              button(
                                'End',
                                Icons.call_end,
                                () => unawaited(controller.hangUp()),
                                color: desk.error,
                              ),
                            ],
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}
