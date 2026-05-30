import 'package:flutter/foundation.dart';
import 'task_model.dart';

enum RepeatSchedule { daily, weekdays }

@immutable
class RepeatTemplate {
  final String id;
  final String title;
  final String? notes;
  final TaskEffort effort;
  final RepeatSchedule schedule;
  final Set<int> weekdays; // 1=Mon…7=Sun, used when schedule == weekdays
  final bool isPaused;
  final int consecutiveSkips;
  final DateTime createdAt;
  final int? reminderHour;
  final int? reminderMinute;

  const RepeatTemplate({
    required this.id,
    required this.title,
    this.notes,
    this.effort = TaskEffort.medium,
    this.schedule = RepeatSchedule.daily,
    this.weekdays = const {},
    this.isPaused = false,
    this.consecutiveSkips = 0,
    required this.createdAt,
    this.reminderHour,
    this.reminderMinute,
  });

  bool matchesWeekday(int weekday) {
    if (isPaused) return false;
    return switch (schedule) {
      RepeatSchedule.daily => true,
      RepeatSchedule.weekdays => weekdays.contains(weekday),
    };
  }

  String get scheduleLabel {
    if (schedule == RepeatSchedule.daily) return 'Every day';
    if (weekdays.isEmpty) return 'No days selected';
    const names = {1: 'Mon', 2: 'Tue', 3: 'Wed', 4: 'Thu', 5: 'Fri', 6: 'Sat', 7: 'Sun'};
    final sorted = weekdays.toList()..sort();
    return sorted.map((d) => names[d] ?? '').join(', ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'effort': effort.name,
        'schedule': schedule.name,
        'weekdays': weekdays.toList(),
        'isPaused': isPaused,
        'consecutiveSkips': consecutiveSkips,
        'createdAt': createdAt.toIso8601String(),
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
      };

  factory RepeatTemplate.fromJson(Map<String, dynamic> d) => RepeatTemplate(
        id: d['id'] as String,
        title: d['title'] as String,
        notes: d['notes'] as String?,
        effort: TaskEffort.values.byName(d['effort'] as String? ?? 'medium'),
        schedule:
            RepeatSchedule.values.byName(d['schedule'] as String? ?? 'daily'),
        weekdays: d['weekdays'] != null
            ? Set<int>.from((d['weekdays'] as List).cast<int>())
            : const {},
        isPaused: d['isPaused'] as bool? ?? false,
        consecutiveSkips: d['consecutiveSkips'] as int? ?? 0,
        createdAt: DateTime.parse(d['createdAt'] as String),
        reminderHour: d['reminderHour'] as int?,
        reminderMinute: d['reminderMinute'] as int?,
      );

  RepeatTemplate copyWith({
    String? title,
    String? notes,
    TaskEffort? effort,
    RepeatSchedule? schedule,
    Set<int>? weekdays,
    bool? isPaused,
    int? consecutiveSkips,
    int? reminderHour,
    int? reminderMinute,
    bool clearReminder = false,
  }) =>
      RepeatTemplate(
        id: id,
        title: title ?? this.title,
        notes: notes ?? this.notes,
        effort: effort ?? this.effort,
        schedule: schedule ?? this.schedule,
        weekdays: weekdays ?? this.weekdays,
        isPaused: isPaused ?? this.isPaused,
        consecutiveSkips: consecutiveSkips ?? this.consecutiveSkips,
        createdAt: createdAt,
        reminderHour:
            clearReminder ? null : (reminderHour ?? this.reminderHour),
        reminderMinute:
            clearReminder ? null : (reminderMinute ?? this.reminderMinute),
      );
}
