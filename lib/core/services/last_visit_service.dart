import 'package:shared_preferences/shared_preferences.dart';

import '../utils/momentum_day.dart';

/// Remembers the day the app was last opened, to tell how long someone was
/// away (shown on the morning check-in).
class LastVisitService {
  LastVisitService._();

  static const _key = 'last_visit_day'; // 'yyyy-MM-dd'

  /// Records today as the latest visit and returns the previous one
  /// (null on the very first open).
  static Future<DateTime?> recordVisit(SharedPreferences prefs) async {
    final previous = prefs.getString(_key);
    final now = momentumToday();
    await prefs.setString(
      _key,
      '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}',
    );
    return previous == null ? null : DateTime.tryParse(previous);
  }

  /// Whole days between [lastVisit] and today (at least 1).
  static int daysSince(DateTime? lastVisit) {
    if (lastVisit == null) return 1;
    final now = momentumToday();
    final days = DateTime.utc(now.year, now.month, now.day)
        .difference(
            DateTime.utc(lastVisit.year, lastVisit.month, lastVisit.day))
        .inDays;
    return days < 1 ? 1 : days;
  }
}
