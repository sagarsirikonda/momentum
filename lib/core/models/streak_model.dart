import 'package:flutter/foundation.dart';

@immutable
class StreakData {
  final int current;
  final int longest;
  final String? lastActiveDate; // "YYYY-MM-DD"
  final bool isPaused;
  final String? pauseReason;
  final int? daysRemaining;

  const StreakData({
    this.current = 0,
    this.longest = 0,
    this.lastActiveDate,
    this.isPaused = false,
    this.pauseReason,
    this.daysRemaining,
  });

  Map<String, dynamic> toJson() => {
        'current': current,
        'longest': longest,
        'lastActiveDate': lastActiveDate,
        'isPaused': isPaused,
        'pauseReason': pauseReason,
        'daysRemaining': daysRemaining,
      };

  factory StreakData.fromJson(Map<String, dynamic> d) => StreakData(
        current: d['current'] as int? ?? 0,
        longest: d['longest'] as int? ?? 0,
        lastActiveDate: d['lastActiveDate'] as String?,
        isPaused: d['isPaused'] as bool? ?? false,
        pauseReason: d['pauseReason'] as String?,
        daysRemaining: d['daysRemaining'] as int?,
      );

  StreakData copyWith({
    int? current,
    int? longest,
    String? lastActiveDate,
    bool? isPaused,
    String? pauseReason,
    bool clearPauseReason = false,
    int? daysRemaining,
    bool clearDaysRemaining = false,
  }) {
    return StreakData(
      current: current ?? this.current,
      longest: longest ?? this.longest,
      lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      isPaused: isPaused ?? this.isPaused,
      pauseReason:
          clearPauseReason ? null : (pauseReason ?? this.pauseReason),
      daysRemaining:
          clearDaysRemaining ? null : (daysRemaining ?? this.daysRemaining),
    );
  }
}
