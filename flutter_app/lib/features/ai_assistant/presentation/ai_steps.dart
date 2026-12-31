import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/ai_assistant/ai_chat.dart';
import 'package:perioxia_crm/features/ai_assistant/tool_summary.dart';

/// The web's "Supporting data": what each tool did, folded away.
class AiSteps extends StatelessWidget {
  const AiSteps(this.steps, {super.key});

  final List<AiStep> steps;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    // A step that did not run must not stay hidden.
    initiallyExpanded: steps.any((step) => !step.succeeded),
    title: Text(context.t('Supporting data')),
    subtitle: Text(context.t('{count} step(s)', {'count': steps.length})),
    children: [for (final step in steps) _Step(step)],
  );
}

class _Step extends StatelessWidget {
  const _Step(this.step);

  final AiStep step;

  String _json(Object value) =>
      const JsonEncoder.withIndent('  ').convert(value);

  @override
  Widget build(BuildContext context) {
    final tone = step.succeeded ? context.desk.success : context.desk.warning;
    final ran = step.outcome == 'Done' || step.outcome == 'Preview';
    final lines = ran
        ? summarizeTool(step.action, step.params, step.result)
        : const <SummaryLine>[];
    final inputs = [
      for (final entry in step.params.entries)
        if (entry.value != null)
          '${entry.key}: '
              '${entry.value is Map || entry.value is List ? jsonEncode(entry.value) : entry.value}',
    ];
    final muted = TextStyle(fontSize: 12, color: context.desk.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                step.succeeded
                    ? Icons.check_circle_outline
                    : Icons.error_outline,
                size: 16,
                color: tone,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  [
                    context.t(aiToolName(step.action)),
                    context.t(step.outcome),
                  ].join(' · '),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (step.reason != null) Text(step.reason!, style: muted),
          if (step.hint != null) Text(step.hint!, style: muted),
          for (final (source, args) in lines)
            Text('• ${context.t(source, args)}'),
          if (ran && lines.isEmpty)
            Text(
              context.t('See technical details for the raw response.'),
              style: muted,
            ),
          if (inputs.isNotEmpty)
            Text('${context.t('Inputs')}: ${inputs.join(' · ')}', style: muted),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            title: Text(context.t('Technical details (JSON)'), style: muted),
            children: [
              SelectableText(
                '${step.action}\n${context.t('Parameters')}: '
                '${_json(step.params)}\n${context.t('Raw result')}: '
                '${_json(step.result)}',
                style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
