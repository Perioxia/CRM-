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
  const AiStep({required this.action, required this.result});

  factory AiStep.fromJson(Map<String, dynamic> json) => AiStep(
    action: json['action'] as String,
    result: json['result'] as Map<String, dynamic>,
  );

  final String action;
  final Map<String, dynamic> result;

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

  final bool fromUser;
  final String text;
  final List<AiStep> steps;
  final bool failed;
}

typedef AiChatState = ({List<AiTurn> turns, bool sending});

/// The conversation so far, kept until the user or team changes.
final aiChatProvider = NotifierProvider<AiChat, AiChatState>(AiChat.new);

class AiChat extends Notifier<AiChatState> {
  @override
  AiChatState build() {
    ref.watch(dataScopeProvider);
    return (turns: const [], sending: false);
  }

  Future<void> send(String message, {required bool dryRun}) async {
    if (state.sending) return;
    final scope = ref.read(dataScopeProvider);
    final user = ref.read(authProvider).user;
    final api = ref.read(apiClientProvider);
    final turns = [...state.turns, AiTurn(fromUser: true, text: message)];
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
            'page_title': 'AI Assistant',
          },
        },
        // The server waits on an AI model and may run several tools.
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      final data = response.data as Map<String, dynamic>;
      reply = AiTurn(
        fromUser: false,
        text: data['message'] as String,
        steps: [
          for (final step in data['executed_actions'] as List)
            AiStep.fromJson(step as Map<String, dynamic>),
        ],
      );
    } catch (error) {
      reply = AiTurn(fromUser: false, text: errorMessage(error), failed: true);
    }
    // An answer for another user or team is dropped.
    if (!ref.mounted || ref.read(dataScopeProvider) != scope) return;
    state = (turns: [...turns, reply], sending: false);
  }
}
