import '../models/user_settings_model.dart';
import '../services/hive_service.dart';

/// The day Momentum is on right now.
///
/// A Momentum day ends at the daily reset (2:30 AM by default), not at
/// midnight: at 12:39 AM on 13 Dec it is still 12 Dec. Use this wherever the
/// app asks "which day is today" (logs, score, streak, Today's lists,
/// weekdays). Real moments in time, like when a task was completed or when a
/// reminder fires, stay plain `DateTime.now()`.
///
/// Returns a date only (midnight), like `DateUtils.dateOnly`.
DateTime momentumToday([DateTime? at]) {
  final now = at ?? DateTime.now();
  final settings = HiveService.instance.getSettings() ?? const UserSettings();
  final reset = DateTime(now.year, now.month, now.day,
      settings.dailyResetHour, settings.dailyResetMinute);
  return now.isBefore(reset)
      ? DateTime(now.year, now.month, now.day - 1)
      : DateTime(now.year, now.month, now.day);
}

/// The Momentum day a moment in time belongs to: a routine logged or a task
/// completed at 12:39 AM on 13 Dec belongs to 12 Dec. Only for real
/// timestamps; a date that is already a day (a scheduled date at midnight)
/// must not go through this, or it would move back a day.
DateTime momentumDayOf(DateTime moment) => momentumToday(moment);

/// [momentumToday] as a `yyyy-MM-dd` key, the format daily logs and the
/// streak use.
String momentumTodayKey([DateTime? at]) {
  final d = momentumToday(at);
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// Whether the moment [moment] belongs to the current Momentum day.
bool happenedMomentumToday(DateTime moment) {
  final d = momentumDayOf(moment);
  final t = momentumToday();
  return d.year == t.year && d.month == t.month && d.day == t.day;
}

/// The day after [momentumToday]: what "Tomorrow" means in task forms.
DateTime momentumTomorrow() {
  final t = momentumToday();
  return DateTime(t.year, t.month, t.day + 1);
}
