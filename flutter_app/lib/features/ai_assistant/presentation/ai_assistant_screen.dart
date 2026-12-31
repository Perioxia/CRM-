import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/ai_assistant/ai_chat.dart';

class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _input = TextEditingController();
  bool _dryRun = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    final message = _input.text.trim();
    if (message.isEmpty || ref.read(aiChatProvider).sending) return;
    _input.clear();
    setState(() {});
    ref.read(aiChatProvider.notifier).send(message, dryRun: _dryRun);
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(aiChatProvider);
    final canSend = !chat.sending && _input.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('AI Assistant'))),
      body: Column(
        children: [
          Expanded(
            child: chat.turns.isEmpty
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          size: 40,
                          color: context.desk.accent,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.t(
                            'Ask anything about revenue, pipeline, and company status. MD/Manager can also execute team and ledger commands.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.desk.textSecondary),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    // Newest at the bottom and kept in view.
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: chat.turns.length,
                    itemBuilder: (context, index) =>
                        _Turn(turn: chat.turns[chat.turns.length - 1 - index]),
                  ),
          ),
          if (chat.sending) ...[
            const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                context.t('Working on your request'),
                style: TextStyle(fontSize: 12, color: context.desk.textMuted),
              ),
            ),
          ],
          Material(
            color: context.desk.surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 4, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheckboxListTile(
                      value: _dryRun,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        context.t('Preview only (do not apply changes)'),
                      ),
                      onChanged: (value) =>
                          setState(() => _dryRun = value ?? false),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 8000,
                            textInputAction: TextInputAction.send,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: context.t('Type a message'),
                              isDense: true,
                              counterText: '',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: context.t('Send'),
                          onPressed: canSend ? _send : null,
                          icon: const Icon(Icons.send),
                          color: context.desk.accent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Turn extends StatelessWidget {
  const _Turn({required this.turn});

  final AiTurn turn;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 8),
      color: turn.fromUser ? context.desk.accentSubtle : context.desk.surface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t(turn.fromUser ? 'You' : 'AI'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: context.desk.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              turn.failed
                  ? context.t("I couldn't run that: {reason}", {
                      'reason': context.t(turn.text),
                    })
                  : turn.text,
              style: turn.failed ? TextStyle(color: context.desk.error) : null,
            ),
            for (final step in turn.steps)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      step.succeeded
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      size: 16,
                      color: step.succeeded
                          ? context.desk.success
                          : context.desk.warning,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [
                          context.t(aiToolName(step.action)),
                          context.t(step.outcome),
                          ?step.reason,
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 12,
                          color: context.desk.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
