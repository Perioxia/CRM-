import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/softphone/softphone_controller.dart';

/// "Call" on a lead or client, placed through the company's Twilio number.
class SoftphoneCallButton extends ConsumerStatefulWidget {
  const SoftphoneCallButton({
    super.key,
    this.leadId,
    this.clientId,
    this.dealId,
    required this.toPhone,
    this.label,
    this.onPlaced,
  });

  final int? leadId;
  final int? clientId;
  final int? dealId;
  final String? toPhone;
  final String? label;
  final VoidCallback? onPlaced;

  @override
  ConsumerState<SoftphoneCallButton> createState() =>
      _SoftphoneCallButtonState();
}

class _SoftphoneCallButtonState extends ConsumerState<SoftphoneCallButton> {
  bool _busy = false;
  String _error = '';

  Future<void> _call(String phone) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await ref
          .read(softphoneProvider.notifier)
          .placeCall(
            leadId: widget.leadId,
            clientId: widget.clientId,
            dealId: widget.dealId,
            toPhone: phone,
            label: widget.label,
          );
      widget.onPlaced?.call();
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final softphone = ref.watch(softphoneProvider);
    final role = appRoleOf(ref.watch(authProvider).user);
    final desk = context.desk;

    if (!softphone.enabled) {
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.t('In-app calling'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                context.t(
                  softphone.error.isEmpty
                      ? 'Twilio is not configured yet.'
                      : softphone.error,
                ),
                style: TextStyle(fontSize: 12, color: desk.textSecondary),
              ),
              Wrap(
                spacing: 8,
                children: [
                  if (softphone.error.isNotEmpty)
                    TextButton(
                      onPressed: () => unawaited(
                        ref.read(softphoneProvider.notifier).refresh(),
                      ),
                      child: Text(context.t('Retry')),
                    ),
                  if (canAccess('/settings/telephony', role))
                    TextButton(
                      onPressed: () => context.push('/settings/telephony'),
                      child: Text(context.t('Open Telephony settings')),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final phone = widget.toPhone?.trim() ?? '';
    final idle = softphone.status == CallStatus.idle;
    final enabled = softphone.ready && idle && !_busy && phone.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
              backgroundColor: desk.success,
              foregroundColor: desk.textInverse,
            ),
            onPressed: enabled ? () => unawaited(_call(phone)) : null,
            icon: const Icon(Icons.call),
            label: Text(
              context.t(
                phone.isEmpty
                    ? 'Add a phone number first'
                    : !softphone.ready
                    ? 'Connecting phone…'
                    : _busy || !idle
                    ? 'In a call…'
                    : 'Call from CRM',
              ),
            ),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                context.t(_error),
                style: TextStyle(fontSize: 12, color: desk.error),
              ),
            ),
        ],
      ),
    );
  }
}
