import 'package:flutter/foundation.dart';

enum RecoveryCategory { physical, mental, environmental, digital, discipline, reflection }

enum RecoveryStatus { pending, completed, expired }

@immutable
class RecoveryTaskTemplate {
  final String id;
  final String title;
  final int level; // 1–4
  final RecoveryCategory category;

  const RecoveryTaskTemplate({
    required this.id,
    required this.title,
    required this.level,
    required this.category,
  });
}

@immutable
class RecoveryTask {
  final String id;
  final String templateId;
  final String title;
  final int level; // 1–4
  final RecoveryCategory category;
  final RecoveryStatus status;
  final String assignedDate; // 'yyyy-MM-dd'
  final String dueDate;      // 'yyyy-MM-dd'
  final DateTime? completedAt;
  final String? sourceTaskId; // id of the TaskModel that triggered this recovery task

  const RecoveryTask({
    required this.id,
    required this.templateId,
    required this.title,
    required this.level,
    required this.category,
    required this.status,
    required this.assignedDate,
    required this.dueDate,
    this.completedAt,
    this.sourceTaskId,
  });

  // L1 = 2 pts, L2 = 3 pts, L3/L4 = 5 pts
  int get points => switch (level) {
        1 => 2,
        2 => 3,
        _ => 5,
      };

  RecoveryTask copyWith({
    RecoveryStatus? status,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) =>
      RecoveryTask(
        id: id,
        templateId: templateId,
        title: title,
        level: level,
        category: category,
        status: status ?? this.status,
        assignedDate: assignedDate,
        dueDate: dueDate,
        completedAt:
            clearCompletedAt ? null : (completedAt ?? this.completedAt),
        sourceTaskId: sourceTaskId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'templateId': templateId,
        'title': title,
        'level': level,
        'category': category.index,
        'status': status.index,
        'assignedDate': assignedDate,
        'dueDate': dueDate,
        'completedAt': completedAt?.toIso8601String(),
        'sourceTaskId': sourceTaskId,
      };

  factory RecoveryTask.fromJson(Map<String, dynamic> json) => RecoveryTask(
        id: json['id'] as String,
        templateId: json['templateId'] as String,
        title: json['title'] as String,
        level: json['level'] as int,
        category: RecoveryCategory.values[json['category'] as int],
        status: RecoveryStatus.values[json['status'] as int],
        assignedDate: json['assignedDate'] as String,
        dueDate: json['dueDate'] as String,
        completedAt: json['completedAt'] != null
            ? DateTime.parse(json['completedAt'] as String)
            : null,
        sourceTaskId: json['sourceTaskId'] as String?,
      );
}
