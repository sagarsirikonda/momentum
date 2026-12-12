import 'package:flutter/foundation.dart';

enum NotificationTiming { scheduledTime, timeWindow, onlyWhenOverdue }

enum NotificationTone { neutral, calm, firm }

@immutable
class UserSettings {
  final int tasksPerDay;
  final int dailyResetHour;
  final int dailyResetMinute;
  final bool partialCompletion;
  final bool notificationsEnabled;
  final int notificationStartHour;
  final int notificationStartMinute;
  final int notificationEndHour;
  final int notificationEndMinute;
  final Set<int> notificationDays;
  final NotificationTiming notificationTiming;
  final NotificationTone notificationTone;
  final bool taskReminders;
  final bool routineReminders;
  final bool recoveryNotifications;
  final bool isPro;
  final DateTime? proValidUntil;

  const UserSettings({
    this.tasksPerDay = 4,
    this.dailyResetHour = 2,
    this.dailyResetMinute = 30,
    this.partialCompletion = false,
    this.notificationsEnabled = true,
    this.notificationStartHour = 6,
    this.notificationStartMinute = 30,
    this.notificationEndHour = 0,
    this.notificationEndMinute = 30,
    this.notificationDays = const {1, 2, 3, 4, 5, 6, 7},
    this.notificationTiming = NotificationTiming.scheduledTime,
    this.notificationTone = NotificationTone.neutral,
    this.taskReminders = true,
    this.routineReminders = true,
    this.recoveryNotifications = true,
    this.isPro = true, // BETA TESTING — revert before release
    this.proValidUntil,
  });

  Map<String, dynamic> toJson() => {
        'tasksPerDay': tasksPerDay,
        'dailyResetHour': dailyResetHour,
        'dailyResetMinute': dailyResetMinute,
        'partialCompletion': partialCompletion,
        'notificationsEnabled': notificationsEnabled,
        'notificationStartHour': notificationStartHour,
        'notificationStartMinute': notificationStartMinute,
        'notificationEndHour': notificationEndHour,
        'notificationEndMinute': notificationEndMinute,
        'notificationDays': notificationDays.toList(),
        'notificationTiming': notificationTiming.name,
        'notificationTone': notificationTone.name,
        'taskReminders': taskReminders,
        'routineReminders': routineReminders,
        'recoveryNotifications': recoveryNotifications,
        'isPro': isPro,
        'proValidUntil': proValidUntil?.toIso8601String(),
      };

  factory UserSettings.fromJson(Map<String, dynamic> d) => UserSettings(
        tasksPerDay: d['tasksPerDay'] as int? ?? 4,
        dailyResetHour: d['dailyResetHour'] as int? ?? 2,
        dailyResetMinute: d['dailyResetMinute'] as int? ?? 30,
        partialCompletion: d['partialCompletion'] as bool? ?? false,
        notificationsEnabled:
            d['notificationsEnabled'] as bool? ?? true,
        notificationStartHour: d['notificationStartHour'] as int? ?? 6,
        notificationStartMinute: d['notificationStartMinute'] as int? ?? 30,
        notificationEndHour: d['notificationEndHour'] as int? ?? 0,
        notificationEndMinute: d['notificationEndMinute'] as int? ?? 30,
        notificationDays: d['notificationDays'] != null
            ? Set<int>.from(
                (d['notificationDays'] as List<dynamic>).cast<int>())
            : const {1, 2, 3, 4, 5, 6, 7},
        notificationTiming: d['notificationTiming'] != null
            ? NotificationTiming.values
                .byName(d['notificationTiming'] as String)
            : NotificationTiming.scheduledTime,
        notificationTone: d['notificationTone'] != null
            ? NotificationTone.values
                .byName(d['notificationTone'] as String)
            : NotificationTone.neutral,
        taskReminders: d['taskReminders'] as bool? ?? true,
        routineReminders: d['routineReminders'] as bool? ?? true,
        recoveryNotifications:
            d['recoveryNotifications'] as bool? ?? true,
        isPro: d['isPro'] as bool? ?? true, // BETA TESTING — revert before release
        proValidUntil: d['proValidUntil'] != null
            ? DateTime.tryParse(d['proValidUntil'] as String)
            : null,
      );

  UserSettings copyWith({
    int? tasksPerDay,
    int? dailyResetHour,
    int? dailyResetMinute,
    bool? partialCompletion,
    bool? notificationsEnabled,
    int? notificationStartHour,
    int? notificationStartMinute,
    int? notificationEndHour,
    int? notificationEndMinute,
    Set<int>? notificationDays,
    NotificationTiming? notificationTiming,
    NotificationTone? notificationTone,
    bool? taskReminders,
    bool? routineReminders,
    bool? recoveryNotifications,
    bool? isPro,
    DateTime? proValidUntil,
  }) {
    return UserSettings(
      tasksPerDay: tasksPerDay ?? this.tasksPerDay,
      dailyResetHour: dailyResetHour ?? this.dailyResetHour,
      dailyResetMinute: dailyResetMinute ?? this.dailyResetMinute,
      partialCompletion: partialCompletion ?? this.partialCompletion,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notificationStartHour: notificationStartHour ?? this.notificationStartHour,
      notificationStartMinute: notificationStartMinute ?? this.notificationStartMinute,
      notificationEndHour: notificationEndHour ?? this.notificationEndHour,
      notificationEndMinute: notificationEndMinute ?? this.notificationEndMinute,
      notificationDays: notificationDays ?? this.notificationDays,
      notificationTiming: notificationTiming ?? this.notificationTiming,
      notificationTone: notificationTone ?? this.notificationTone,
      taskReminders: taskReminders ?? this.taskReminders,
      routineReminders: routineReminders ?? this.routineReminders,
      recoveryNotifications: recoveryNotifications ?? this.recoveryNotifications,
      isPro: isPro ?? this.isPro,
      proValidUntil: proValidUntil ?? this.proValidUntil,
    );
  }
}
