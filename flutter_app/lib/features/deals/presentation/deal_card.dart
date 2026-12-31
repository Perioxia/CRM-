import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/presentation/stage_move.dart';

class DealCard extends ConsumerWidget {
  const DealCard({
    super.key,
    required this.deal,
    required this.onTap,
    this.showStage = false,
  });

  final Deal deal;
  final VoidCallback onTap;
  final bool showStage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moving = ref.watch(movingDealsProvider).contains(deal.id);
    final facts = [
      if (deal.effectiveProbability != null)
        context.t('{percent}% probability', {
          'percent': deal.effectiveProbability,
        }),
      if (deal.expectedClose != null)
        context.t('Closes {date}', {'date': formatDate(deal.expectedClose)}),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deal.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      formatInr(deal.amount),
                      style: TextStyle(
                        color: context.desk.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (facts.isNotEmpty)
                      Text(
                        facts.join(' · '),
                        style: TextStyle(
                          fontSize: 13,
                          color: context.desk.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (showStage && deal.stageName != null)
                          Tag(deal.stageName!, context.desk.info),
                        if (deal.missingNextActivity)
                          Tag(context.t('No next step'), context.desk.warning),
                        if (deal.approvalPending || deal.approvalRejected)
                          ApprovalTag(deal.approvalStatus),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox.square(
                dimension: 48,
                child: moving
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        tooltip: context.t('Move to stage'),
                        icon: const Icon(Icons.swap_horiz),
                        onPressed: () => moveDealStage(context, ref, deal),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
