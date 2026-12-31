import 'package:perioxia_crm/core/format/format.dart';

/// A row of `GET /api/tasks/list`.
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.status,
    this.description,
    this.priority,
    this.due,
    this.entity,
    this.entityType,
    this.assignedByManager = false,
  });

  final int id;
  final String title;
  final String status;
  final String? description;
  final String? priority;
  final DateTime? due;

  /// Name of the lead or client, or `Internal`.
  final String? entity;

  /// `Lead`, `Client` or `System`.
  final String? entityType;
  final bool assignedByManager;

  bool get isCompleted => status == 'Completed';
  bool get hasRecord => entityType == 'Lead' || entityType == 'Client';

  factory Task.fromJson(Map<String, dynamic> json) => Task(
    id: json['id'] as int,
    title: json['title'] as String,
    status: json['status'] as String,
    description: json['description'] as String?,
    priority: json['priority'] as String?,
    due: parseApiDate(json['due_date_iso']),
    entity: json['entity'] as String?,
    entityType: json['entityType'] as String?,
    assignedByManager: json['assignedBy'] == 'manager',
  );
}
