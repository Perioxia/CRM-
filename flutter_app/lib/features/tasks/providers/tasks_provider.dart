import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/task.dart';
import 'package:perioxia_crm/data/repositories/task_repository.dart';

final tasksProvider = FutureProvider.autoDispose<List<Task>>(
  (ref) => ref.watch(taskRepositoryProvider).getAllTasks(),
);
