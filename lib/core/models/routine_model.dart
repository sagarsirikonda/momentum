import 'package:flutter/foundation.dart';

import '../utils/momentum_day.dart';

@immutable
class TimeOfDayModel {
  final int hour;
  final int minute;

  const TimeOfDayModel({required this.hour, required this.minute});

  String format() {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Map<String, dynamic> toJson() => {'hour': hour, 'minute': minute};

  factory TimeOfDayModel.fromJson(Map<String, dynamic> json) => TimeOfDayModel(
        hour: json['hour'] as int,
        minute: json['minute'] as int,
      );
}

@immutable
class RoutineLog {
  final DateTime date;
  final int minutesLogged;
  final TimeOfDayModel? actualStart;
  final TimeOfDayModel? actualEnd;

  const RoutineLog({
    required this.date,
    required this.minutesLogged,
    this.actualStart,
    this.actualEnd,
  });

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'minutesLogged': minutesLogged,
        'actualStart': actualStart?.toJson(),
        'actualEnd': actualEnd?.toJson(),
      };

  factory RoutineLog.fromJson(Map<String, dynamic> json) => RoutineLog(
        date: DateTime.parse(json['date'] as String),
        minutesLogged: json['minutesLogged'] as int,
        actualStart: json['actualStart'] != null
            ? TimeOfDayModel.fromJson(
                json['actualStart'] as Map<String, dynamic>)
            : null,
        actualEnd: json['actualEnd'] != null
            ? TimeOfDayModel.fromJson(json['actualEnd'] as Map<String, dynamic>)
            : null,
      );
}

@immutable
class RoutineModel {
  final String id;
  final String name;
  final int durationHours;
  final int durationMinutes;
  final TimeOfDayModel? plannedStart;
  final TimeOfDayModel? plannedEnd;
  final List<RoutineLog> recentLogs;
  final DateTime createdAt;
  final Set<int> activeDays; // 1=Mon..7=Sun
  /// Set when the user deletes the routine. It is then hidden everywhere
  /// (Today, score, reminders) but its history is kept, so re-adding a
  /// routine with the same name can continue it.
  final DateTime? archivedAt;

  const RoutineModel({
    required this.id,
    required this.name,
    required this.durationHours,
    required this.durationMinutes,
    this.plannedStart,
    this.plannedEnd,
    this.recentLogs = const [],
    required this.createdAt,
    this.activeDays = const {1, 2, 3, 4, 5, 6, 7},
    this.archivedAt,
  });

  bool get isArchived => archivedAt != null;

  bool isActiveToday() => activeDays.contains(momentumToday().weekday);

  int get totalMinutes => durationHours * 60 + durationMinutes;

  String get durationLabel {
    if (durationHours > 0 && durationMinutes > 0) {
      return '${durationHours}h ${durationMinutes}m';
    } else if (durationHours > 0) {
      return '${durationHours}h';
    }
    return '${durationMinutes}m';
  }

  String? get plannedTimeLabel {
    if (plannedStart == null || plannedEnd == null) return null;
    return '${plannedStart!.format()} – ${plannedEnd!.format()}';
  }

  RoutineModel copyWith({
    String? id,
    String? name,
    int? durationHours,
    int? durationMinutes,
    TimeOfDayModel? plannedStart,
    TimeOfDayModel? plannedEnd,
    List<RoutineLog>? recentLogs,
    DateTime? createdAt,
    Set<int>? activeDays,
    DateTime? archivedAt,
    bool clearArchivedAt = false,
  }) {
    return RoutineModel(
      id: id ?? this.id,
      name: name ?? this.name,
      durationHours: durationHours ?? this.durationHours,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      plannedStart: plannedStart ?? this.plannedStart,
      plannedEnd: plannedEnd ?? this.plannedEnd,
      recentLogs: recentLogs ?? this.recentLogs,
      createdAt: createdAt ?? this.createdAt,
      activeDays: activeDays ?? this.activeDays,
      archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'durationHours': durationHours,
        'durationMinutes': durationMinutes,
        'plannedStart': plannedStart?.toJson(),
        'plannedEnd': plannedEnd?.toJson(),
        'recentLogs': recentLogs.map((l) => l.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'activeDays': activeDays.toList(),
        'archivedAt': archivedAt?.toIso8601String(),
      };

  factory RoutineModel.fromJson(Map<String, dynamic> json) => RoutineModel(
        id: json['id'] as String,
        name: json['name'] as String,
        durationHours: json['durationHours'] as int,
        durationMinutes: json['durationMinutes'] as int,
        plannedStart: json['plannedStart'] != null
            ? TimeOfDayModel.fromJson(
                json['plannedStart'] as Map<String, dynamic>)
            : null,
        plannedEnd: json['plannedEnd'] != null
            ? TimeOfDayModel.fromJson(
                json['plannedEnd'] as Map<String, dynamic>)
            : null,
        recentLogs: (json['recentLogs'] as List<dynamic>)
            .map((e) => RoutineLog.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(json['createdAt'] as String),
        activeDays: json['activeDays'] != null
            ? Set<int>.from((json['activeDays'] as List<dynamic>).cast<int>())
            : const {1, 2, 3, 4, 5, 6, 7},
        archivedAt: json['archivedAt'] != null
            ? DateTime.parse(json['archivedAt'] as String)
            : null,
      );
}
