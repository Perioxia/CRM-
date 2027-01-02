import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/ai_assistant/ai_chat.dart';
import 'package:perioxia_crm/features/ai_assistant/presentation/ai_steps.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

/// The web names the assistant after the role's own page.
String aiTitle(AppRole? role) => switch (role) {
  AppRole.admin => 'Admin AI Assistant',
  AppRole.manager => 'Manager AI Assistant',
  AppRole.md => 'MD AI Assistant',
  AppRole.purchase => 'Purchase AI Assistant',
  AppRole.sales => 'Sales AI Assistant',
  _ => 'AI Assistant',
};

String _hint(AppRole? role) => switch (role) {
  AppRole.md || AppRole.manager || AppRole.admin =>
    'Try: "Create team Alpha and add an expense entry to daily_expenses"',
  AppRole.sales => 'Try: "List teams" or "Create a task for Alex due Friday"',
  _ => 'Try: "What is today revenue and current business snapshot?"',
};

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
    ref
        .read(aiChatProvider.notifier)
        .send(
          message,
          dryRun: _dryRun,
          pageTitle: aiTitle(appRoleOf(ref.read(authProvider).user)),
        );
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(aiChatProvider);
    final canSend = !chat.sending && _input.text.trim().isNotEmpty;
    final role = appRoleOf(ref.watch(authProvider).user);
    return Scaffold(
      appBar: AppBar(title: Text(context.t(aiTitle(role)))),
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
          if (chat.sending) const AgentProcessingCard(),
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
                              hintText: context.t(_hint(role)),
                              hintMaxLines: 2,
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
                  : (turn.text == 'Done — see tool results below.' ||
                        turn.text == 'Done.')
                  ? context.t(turn.text)
                  : turn.text,
              style: turn.failed ? TextStyle(color: context.desk.error) : null,
            ),
            if (turn.failed && _providerMissing(turn.text))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.t(
                    'This is a server configuration issue. OpenAI or Gemini API keys are not set on your backend. Add OPENAI_KEY or GEMINI_API_KEY, restart the API, then try again.',
                  ),
                  style: TextStyle(color: context.desk.warning),
                ),
              ),
            if (turn.steps.isNotEmpty) AiSteps(turn.steps),
          ],
        ),
      ),
    );
  }
}

bool _providerMissing(String message) =>
    message.contains('No AI provider configured') ||
    message.contains('OPENAI_KEY') ||
    message.contains('GEMINI_API_KEY');

const _phases = [
  'Understanding your request',
  'Calling AI to plan tools and parameters',
  'Executing and validating actions',
];

/// The web's three stages of a request rendered as a vertical checklist.
/// They move on by time, as there: the server answers once, with everything.
class AgentProcessingCard extends StatefulWidget {
  const AgentProcessingCard({super.key});

  @override
  State<AgentProcessingCard> createState() => _AgentProcessingCardState();
}

class _AgentProcessingCardState extends State<AgentProcessingCard> {
  int _phase = 0;
  late final List<Timer> _timers;

  @override
  void initState() {
    super.initState();
    _timers = [
      Timer(const Duration(milliseconds: 450), () {
        if (mounted) setState(() => _phase = 1);
      }),
      Timer(const Duration(milliseconds: 1300), () {
        if (mounted) setState(() => _phase = 2);
      }),
    ];
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
    color: context.desk.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: context.desk.border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.t('Working on your request'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.desk.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final (index, phase) in _phases.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: Center(
                      child: index < _phase
                          ? Icon(
                              Icons.check_circle,
                              size: 16,
                              color: context.desk.success,
                            )
                          : index == _phase
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: context.desk.accent,
                              ),
                            )
                          : Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: context.desk.borderStrong,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.t(phase),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: index == _phase
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: index < _phase
                            ? context.desk.textSecondary
                            : index == _phase
                            ? context.desk.textPrimary
                            : context.desk.textMuted,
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
