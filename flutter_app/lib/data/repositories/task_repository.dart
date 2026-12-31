import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/models/task.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(ref.watch(apiClientProvider));
});

class TaskRepository {
  final ApiClient _api;

  TaskRepository(this._api);

  static const pageSize = 500;

  /// Every task the user may see. The screen groups them by due day, which the
  /// server cannot do, so all pages are read.
  Future<List<Task>> getAllTasks() async {
    final tasks = <Task>[];
    while (true) {
      final response = await _api.get(
        ApiEndpoints.tasksList,
        queryParameters: {'skip': tasks.length, 'limit': pageSize},
      );
      final body = jsonObject(response.data);
      final page = jsonRows(body['items'], Task.fromJson);
      tasks.addAll(page);
      if (page.isEmpty || tasks.length >= (body['total'] as int)) return tasks;
    }
  }

  /// The lead or client a task belongs to; the list rows carry only its name.
  Future<({int? leadId, int? clientId})> getTaskRecord(int id) async {
    final response = await _api.get(ApiEndpoints.taskById(id));
    final body = jsonObject(response.data);
    return (
      leadId: body['lead_id'] as int?,
      clientId: body['client_id'] as int?,
    );
  }

  Future<void> createTask(Map<String, dynamic> data) =>
      _api.post(ApiEndpoints.tasks, data: data);

  Future<void> setStatus(int id, String status) =>
      _api.put(ApiEndpoints.taskById(id), data: {'status': status});

  /// The manager's route: it marks the task as assigned and notifies.
  Future<void> createTeamTask({
    required String title,
    required int assigneeId,
    required String dueDate,
    required String priority,
  }) => _api.post(
    ApiEndpoints.managerTasks,
    queryParameters: {
      'title': title,
      'assignee_id': assigneeId,
      'due_date': dueDate,
      'priority': priority,
    },
  );
}
