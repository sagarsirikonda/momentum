import 'package:flutter/foundation.dart';

import 'routine_model.dart';

@immutable
class DailyLogTask {
  final String id;
  final String title;
  final bool completed;

  const DailyLogTask({
    required this.id,
    required this.title,
    required this.completed,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'completed': completed,
      };

  factory DailyLogTask.fromJson(Map<String, dynamic> j) => DailyLogTask(
        id: j['id'] as String,
        title: j['title'] as String,
        completed: j['completed'] as bool? ?? false,
      );
}

@immutable
class DailyLogRoutine {
  final String id;
  final String name;
  final int plannedMinutes;
  final List<RoutineLog> sessions;

  const DailyLogRoutine({
    required this.id,
    required this.name,
    required this.plannedMinutes,
    required this.sessions,
  });

  int get totalLoggedMinutes =>
      sessions.fold(0, (sum, s) => sum + s.minutesLogged);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'plannedMinutes': plannedMinutes,
        'sessions': sessions.map((s) => s.toJson()).toList(),
      };

  factory DailyLogRoutine.fromJson(Map<String, dynamic> j) => DailyLogRoutine(
        id: j['id'] as String,
        name: j['name'] as String,
        plannedMinutes: j['plannedMinutes'] as int? ?? 0,
        sessions: (j['sessions'] as List<dynamic>? ?? [])
            .map((e) => RoutineLog.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

@immutable
class DailyLog {
  final String date; // "YYYY-MM-DD"
  final List<DailyLogTask> tasks;
  final List<DailyLogRoutine> routines;
  final int score;
  final bool streakDay;
  final DateTime createdAt;

  const DailyLog({
    required this.date,
    required this.tasks,
    required this.routines,
    required this.score,
    required this.streakDay,
    required this.createdAt,
  });

  int get tasksCompleted => tasks.where((t) => t.completed).length;
  int get routinesLogged => routines.where((r) => r.sessions.isNotEmpty).length;

  Map<String, dynamic> toJson() => {
        'date': date,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'routines': routines.map((r) => r.toJson()).toList(),
        'score': score,
        'streakDay': streakDay,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
        date: j['date'] as String,
        tasks: (j['tasks'] as List<dynamic>? ?? [])
            .map((e) => DailyLogTask.fromJson(e as Map<String, dynamic>))
            .toList(),
        routines: (j['routines'] as List<dynamic>? ?? [])
            .map((e) => DailyLogRoutine.fromJson(e as Map<String, dynamic>))
            .toList(),
        score: j['score'] as int? ?? 0,
        streakDay: j['streakDay'] as bool? ?? false,
        createdAt: j['createdAt'] != null
            ? DateTime.parse(j['createdAt'] as String)
            : DateTime.now(),
      );
}
