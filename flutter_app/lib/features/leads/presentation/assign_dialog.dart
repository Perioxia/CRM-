import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Picks a new owner. From the pool the server is asked to refuse if someone
/// else got there first.
class AssignLeadDialog extends ConsumerStatefulWidget {
  const AssignLeadDialog({
    super.key,
    required this.leadId,
    required this.leadName,
    this.currentOwnerId,
    this.onlyIfUnassigned = false,
    this.onAttempted,
  });

  final int leadId;
  final String leadName;
  final int? currentOwnerId;
  final bool onlyIfUnassigned;

  /// Runs after the server has answered, whichever way it went.
  final VoidCallback? onAttempted;

  @override
  ConsumerState<AssignLeadDialog> createState() => _AssignLeadDialogState();
}

class _AssignLeadDialogState extends ConsumerState<AssignLeadDialog> {
  int? _ownerId;

  Future<void> _assign() async {
    final ownerId = _ownerId;
    if (ownerId == null) {
      throw const ApiException(message: 'Select a teammate first.');
    }
    final revision = ref.read(leadsRevisionProvider.notifier);
    try {
      await ref.read(leadRepositoryProvider).updateLead(widget.leadId, {
        'assigned_to_id': ownerId,
        if (widget.onlyIfUnassigned) 'only_if_unassigned': true,
      });
    } finally {
      revision.bump();
      widget.onAttempted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(teammatesProvider(null));
    return AlertDialog(
      title: Text(widget.leadName),
      content: members.when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.t(errorMessage(error)),
              style: TextStyle(color: context.desk.error),
            ),
            TextButton(
              onPressed: () => ref.invalidate(teammatesProvider(null)),
              child: Text(context.t('Retry')),
            ),
          ],
        ),
        data: (all) {
          final others = [
            for (final member in all)
              if (member.id != widget.currentOwnerId) member,
          ];
          if (others.isEmpty) {
            return Text(context.t('No other team members available.'));
          }
          return DropdownButtonFormField<int>(
            isExpanded: true,
            decoration: InputDecoration(labelText: context.t('Assign To')),
            items: [
              for (final member in others)
                DropdownMenuItem(
                  value: member.id,
                  child: Text(member.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _ownerId = value,
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Cancel')),
        ),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            onPressed: run == null
                ? null
                : () => run(
                    _assign,
                    success: 'Lead assigned.',
                    onSuccess: () => Navigator.pop(context),
                  ),
            child: Text(context.t('Assign')),
          ),
        ),
      ],
    );
  }
}
