import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';

class QuoteStatusTag extends StatelessWidget {
  const QuoteStatusTag(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) => switch (status) {
    'accepted' => Tag(context.t('Accepted'), context.desk.success),
    'rejected' => Tag(context.t('Rejected'), context.desk.error),
    'draft' => Tag(context.t('Draft'), context.desk.textSecondary),
    _ => Tag(status, context.desk.textSecondary),
  };
}

/// The total with its billing period, as the server calculated it.
String quoteTotal(BuildContext context, Quote quote) => quote.isMonthly
    ? context.t('{amount} a month', {'amount': formatInr(quote.total)})
    : formatInr(quote.total);

class QuoteTile extends StatelessWidget {
  const QuoteTile(this.quote, {super.key, this.margin, this.actions});

  final Quote quote;
  final EdgeInsetsGeometry? margin;

  /// Buttons under the figures, on the quotations list.
  final Widget? actions;

  @override
  Widget build(BuildContext context) => Card(
    margin: margin ?? const EdgeInsets.only(bottom: 8),
    child: InkWell(
      onTap: () => context.push('/quotes/${quote.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              quote.heading,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '${quote.number} · ${formatDate(quote.createdAt)}',
              style: TextStyle(fontSize: 13, color: context.desk.textSecondary),
            ),
            Text(
              quoteTotal(context, quote),
              style: TextStyle(
                color: context.desk.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (quote.project != null || quote.website != null)
              Text(
                [?quote.project, ?quote.website].join(' · '),
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                QuoteStatusTag(quote.status),
                if (quote.approvalPending || quote.approvalRejected)
                  ApprovalTag(quote.approvalStatus),
              ],
            ),
            ?actions,
          ],
        ),
      ),
    ),
  );
}
