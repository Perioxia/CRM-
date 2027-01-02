import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

/// One tool the assistant ran or declined.
class AiStep {
  const AiStep({
    required this.action,
    required this.params,
    required this.result,
  });

  factory AiStep.fromJson(Map<String, dynamic> json) => AiStep(
    action: json['action'] as String,
    params: json['params'] as Map<String, dynamic>,
    result: json['result'] as Map<String, dynamic>,
  );

  final String action;
  final Map<String, dynamic> params;
  final Map<String, dynamic> result;

  Map<String, dynamic> toJson() => {
    'action': action,
    'params': params,
    'result': result,
  };

  /// What the server suggests doing about a step that did not run.
  String? get hint => succeeded ? null : result['suggestion'] as String?;

  /// An English source for `context.t`.
  String get outcome {
    final status = result['status'];
    if (status == 'skipped') return 'Skipped';
    if (status == 'dry_run') return 'Preview';
    if (status == 'error' || result['ok'] == false) return 'Not completed';
    if (const {
      'no_sales_executives',
      'no_teams_found',
      'no_members_found',
    }.contains(status)) {
      return 'Blocked';
    }
    return 'Done';
  }

  bool get succeeded => outcome == 'Done' || outcome == 'Preview';

  /// The server's reason when the step did not run.
  String? get reason {
    final detail = result['detail'] ?? result['summary'] ?? result['reason'];
    if (succeeded || detail is! String) return null;
    return detail.replaceAll('_', ' ');
  }
}

const _toolNames = {
  'business_snapshot': 'Company snapshot',
  'revenue_summary': 'Revenue summary',
  'team_performance_summary': 'Team performance',
  'monthly_best_sales_exec': 'Best sales executive (month)',
  'get_best_manager': 'Best manager (month)',
  'create_team': 'Create team',
  'create_team_with_members': 'Create team with members',
  'create_top_performing_team': 'Top performers team',
  'create_ledger_entry': 'Ledger entry',
  'create_task': 'Create task',
  'add_team_member': 'Add team member',
  'remove_team_member': 'Remove team member',
  'delete_team': 'Delete team',
  'list_teams': 'List teams',
  'list_company_users': 'List company users',
  'list_tasks': 'List tasks',
  'update_task': 'Update task',
  'complete_task': 'Complete task',
  'delete_task': 'Delete task',
};

String aiToolName(String action) =>
    _toolNames[action] ?? action.replaceAll('_', ' ');

class AiTurn {
  const AiTurn({
    required this.fromUser,
    required this.text,
    this.steps = const [],
    this.failed = false,
  });

  factory AiTurn.fromJson(Map<String, dynamic> json) => AiTurn(
    fromUser: json['role'] == 'user',
    text: json['text'] as String,
    failed: json['failed'] as bool,
    steps: [
      for (final step in json['steps'] as List)
        AiStep.fromJson(step as Map<String, dynamic>),
    ],
  );

  final bool fromUser;
  final String text;
  final List<AiStep> steps;
  final bool failed;

  Map<String, dynamic> toJson() => {
    'role': fromUser ? 'user' : 'assistant',
    'text': text,
    'failed': failed,
    'steps': [for (final step in steps) step.toJson()],
  };
}

/// The web keeps the last sixty messages per user in the browser.
const _kept = 60;

typedef AiChatState = ({List<AiTurn> turns, bool sending});

/// The conversation so far, kept on the device for each user.
final aiChatProvider = NotifierProvider<AiChat, AiChatState>(AiChat.new);

class AiChat extends Notifier<AiChatState> {
  late Future<List<AiTurn>> _restored;

  @override
  AiChatState build() {
    final scope = ref.watch(dataScopeProvider);
    final restored = _restored = _restore(ref.read(authProvider).user?.id);
    restored.then((turns) {
      if (!ref.mounted || ref.read(dataScopeProvider) != scope) return;
      if (state.turns.isEmpty && !state.sending) {
        state = (turns: turns, sending: false);
      }
    });
    return (turns: const [], sending: false);
  }

  static String _key(int userId) => 'ai_chat_$userId';

  Future<List<AiTurn>> _restore(int? userId) async {
    if (userId == null) return const [];
    final raw = await SecureStorage.read(_key(userId));
    if (raw == null) return const [];
    try {
      return [
        for (final turn in jsonDecode(raw) as List)
          AiTurn.fromJson(turn as Map<String, dynamic>),
      ];
    } on Object {
      // An unreadable history cannot be shown, so it is dropped for good.
      await SecureStorage.delete(_key(userId));
      return const [];
    }
  }

  Future<void> _keep(int? userId, List<AiTurn> turns) async {
    if (userId == null) return;
    await SecureStorage.write(
      _key(userId),
      jsonEncode([
        for (final turn in turns.skip(
          turns.length > _kept ? turns.length - _kept : 0,
        ))
          turn.toJson(),
      ]),
    );
  }

  Future<void> send(
    String message, {
    required bool dryRun,
    required String pageTitle,
  }) async {
    if (state.sending) return;
    final scope = ref.read(dataScopeProvider);
    final user = ref.read(authProvider).user;
    final api = ref.read(apiClientProvider);
    final asked = AiTurn(fromUser: true, text: message);
    state = (turns: [...state.turns, asked], sending: true);
    final earlier = state.turns.length > 1
        ? state.turns.sublist(0, state.turns.length - 1)
        : await _restored;
    if (!ref.mounted || ref.read(dataScopeProvider) != scope) return;
    final turns = [...earlier, asked];
    state = (turns: turns, sending: true);
    AiTurn reply;
    try {
      final team = await SecureStorage.read(AppConstants.activeTeamKey);
      final response = await api.post<dynamic>(
        ApiEndpoints.aiAssistant,
        data: {
          'message': message,
          'dry_run': dryRun,
          'context': {
            'role': user?.role,
            'user_id': user?.id,
            'active_team_id': int.tryParse(team ?? ''),
            'recent_messages': [
              for (final turn in turns.skip(
                turns.length > 12 ? turns.length - 12 : 0,
              ))
                {
                  'role': turn.fromUser ? 'user' : 'assistant',
                  'text': turn.text,
                },
            ],
            'page_title': pageTitle,
          },
        },
        // The server waits on an AI model and may run several tools.
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      final rawData = response.data;
      final data = rawData is Map<String, dynamic>
          ? rawData
          : const <String, dynamic>{};
      final rawActions = data['executed_actions'] ?? data['executedActions'];
      final steps = [
        if (rawActions is List)
          for (final step in rawActions)
            if (step is Map<String, dynamic>) AiStep.fromJson(step),
      ];
      final rawMessage = data['message'];
      final text = rawMessage is String && rawMessage.trim().isNotEmpty
          ? rawMessage
          : steps.isNotEmpty
          ? 'Done — see tool results below.'
          : 'Done.';
      reply = AiTurn(fromUser: false, text: text, steps: steps);
    } catch (error) {
      reply = AiTurn(fromUser: false, text: errorMessage(error), failed: true);
    }
    // An answer for another user or team is dropped.
    if (!ref.mounted || ref.read(dataScopeProvider) != scope) return;
    state = (turns: [...turns, reply], sending: false);
    await _keep(user?.id, state.turns);
  }
}
