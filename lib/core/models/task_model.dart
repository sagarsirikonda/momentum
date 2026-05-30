import 'package:flutter/foundation.dart';

enum TaskEffort { low, medium, high }

enum TaskStatus { pending, completed, carriedOver, recovered }

@immutable
class TaskModel {
  final String id;
  final String title;
  final String? notes;
  final TaskEffort effort;
  final TaskStatus status;
  final bool addedToday;
  final DateTime createdAt;
  final DateTime? completedAt;
  final int? carriedDays;
  final DateTime? scheduledDate;
  final DateTime? reminderAt;
  final String? templateId; // links to a RepeatTemplate if created from one

  const TaskModel({
    required this.id,
    required this.title,
    this.notes,
    required this.effort,
    required this.status,
    required this.addedToday,
    required this.createdAt,
    this.completedAt,
    this.carriedDays,
    this.scheduledDate,
    this.reminderAt,
    this.templateId,
  });

  TaskModel copyWith({
    String? id,
    String? title,
    String? notes,
    bool clearNotes = false,
    TaskEffort? effort,
    TaskStatus? status,
    bool? addedToday,
    DateTime? createdAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    int? carriedDays,
    bool clearCarriedDays = false,
    DateTime? scheduledDate,
    bool clearScheduledDate = false,
    DateTime? reminderAt,
    bool clearReminderAt = false,
    String? templateId,
    bool clearTemplateId = false,
  }) {
    return TaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: clearNotes ? null : (notes ?? this.notes),
      effort: effort ?? this.effort,
      status: status ?? this.status,
      addedToday: addedToday ?? this.addedToday,
      createdAt: createdAt ?? this.createdAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      carriedDays: clearCarriedDays ? null : (carriedDays ?? this.carriedDays),
      scheduledDate:
          clearScheduledDate ? null : (scheduledDate ?? this.scheduledDate),
      reminderAt: clearReminderAt ? null : (reminderAt ?? this.reminderAt),
      templateId: clearTemplateId ? null : (templateId ?? this.templateId),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'effort': effort.index,
        'status': status.index,
        'addedToday': addedToday,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'carriedDays': carriedDays,
        'scheduledDate': scheduledDate?.toIso8601String(),
        'reminderAt': reminderAt?.toIso8601String(),
        'templateId': templateId,
      };

  factory TaskModel.fromJson(Map<String, dynamic> json) => TaskModel(
        id: json['id'] as String,
        title: json['title'] as String,
        notes: json['notes'] as String?,
        effort: TaskEffort.values[json['effort'] as int],
        status: TaskStatus.values[json['status'] as int],
        addedToday: json['addedToday'] as bool,
        createdAt: DateTime.parse(json['createdAt'] as String),
        completedAt: json['completedAt'] != null
            ? DateTime.parse(json['completedAt'] as String)
            : null,
        carriedDays: json['carriedDays'] as int?,
        scheduledDate: json['scheduledDate'] != null
            ? DateTime.parse(json['scheduledDate'] as String)
            : null,
        reminderAt: json['reminderAt'] != null
            ? DateTime.parse(json['reminderAt'] as String)
            : null,
        templateId: json['templateId'] as String?,
      );
}
