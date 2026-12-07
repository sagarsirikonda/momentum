import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

/// Shown once on the first open after a daily reset: a calm summary of
/// yesterday (or of the time away), carried-over tasks with what to do with
/// each, and the recovery tasks waiting on Today.
class CheckinScreen extends ConsumerWidget {
  /// Whole days since the previous visit (1 = came back the next day).
  final int daysAway;

  /// Day of the previous visit, when known.
  final DateTime? lastVisit;

  const CheckinScreen({super.key, required this.daysAway, this.lastVisit});

  static final _dayKey = DateFormat('yyyy-MM-dd');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(dailyLogsProvider);
    final streak = ref.watch(streakProvider);
    final tasks = ref.watch(tasksProvider);
    final carried = [...ref.watch(carriedOverTasksProvider)]
      ..sort((a, b) => (b.carriedDays ?? 1).compareTo(a.carriedDays ?? 1));
    final recovery = ref.watch(activeRecoveryTasksProvider);
    final now = DateTime.now();

    final streakText = streak.isPaused
        ? 'Paused'
        : streak.current == 0
            ? 'Starting fresh'
            : '${streak.current} ${streak.current == 1 ? 'day' : 'days'}';

    final away = daysAway > 1;
    final String title;
    final String subtitle;
    final String summaryLabel;
    final List<(String, String)> summary;

    if (away) {
      final lastLog =
          lastVisit == null ? null : logs[_dayKey.format(lastVisit!)];
      title = 'Welcome back';
      subtitle = '$daysAway days since your last visit';
      summaryLabel = 'Since you were away';
      summary = [
        if (lastVisit != null)
          ('Last active', DateFormat('EEE, d MMM').format(lastVisit!)),
        ('Last score', lastLog == null ? '—' : '${lastLog.score} / 100'),
        ('Streak', streakText),
      ];
    } else {
      final yLog = logs[_dayKey.format(now.subtract(const Duration(days: 1)))];
      title = _greeting(now);
      subtitle = DateFormat('EEEE, d MMMM').format(now);
      summaryLabel = 'Yesterday';
      summary = [
        ('Score', '${yLog?.score ?? 0} / 100'),
        (
          'Tasks',
          yLog == null || yLog.tasks.isEmpty
              ? 'None completed'
              : '${yLog.tasksCompleted} of ${yLog.tasks.length} done'
        ),
        ('Streak', streakText),
      ];
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                children: [
                  Text(title, style: AppTextStyles.headingLarge),
                  const SizedBox(height: 6),
                  Text(subtitle,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary)),

                  _SectionLabel(summaryLabel),
                  for (final (label, value) in summary)
                    _ValueRow(label: label, value: value),

                  if (carried.isNotEmpty) ...[
                    const _SectionLabel('Carried over'),
                    for (final t in carried) _CarriedRow(task: t),
                  ],

                  if (recovery.isNotEmpty) ...[
                    const _SectionLabel('Recovery'),
                    for (final r in recovery)
                      _InfoRow(
                        title: r.title,
                        detail: [
                          if (_titleOf(tasks, r.sourceTaskId) case final src?)
                            'For “$src”',
                          'on Today',
                        ].join(' · '),
                        trailing: '+${r.points}',
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: AppButton(
                label: 'Go to today',
                fullWidth: true,
                onPressed: () => context.go('/home'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The check-in shows on the first open after the daily reset, which can be
  /// any time of day, so greet by the clock.
  static String _greeting(DateTime now) {
    final h = now.hour;
    if (h >= 5 && h < 12) return 'Good morning';
    if (h >= 12 && h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String? _titleOf(List<TaskModel> tasks, String? id) {
    if (id == null) return null;
    for (final t in tasks) {
      if (t.id == id) return t.title;
    }
    return null;
  }
}

// ── Rows ──────────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 4),
      child: Text(text,
          style: AppTextStyles.labelMedium
              .copyWith(color: AppColors.textSecondary)),
    );
  }
}

class _Divided extends StatelessWidget {
  final Widget child;

  const _Divided({required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: child,
    );
  }
}

class _ValueRow extends StatelessWidget {
  final String label;
  final String value;

  const _ValueRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return _Divided(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyles.bodyLarge)),
            Text(value,
                style: AppTextStyles.bodyLarge
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String title;
  final String detail;
  final String trailing;

  const _InfoRow({
    required this.title,
    required this.detail,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return _Divided(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyLarge),
                  const SizedBox(height: 2),
                  Text(detail,
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(trailing,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// A carried-over task: "Add to today", or ⋯ for "Move to a date" / "Let go".
class _CarriedRow extends ConsumerWidget {
  final TaskModel task;

  const _CarriedRow({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = (task.carriedDays ?? 1).clamp(1, 3);
    return _Divided(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.title, style: AppTextStyles.bodyLarge),
                  const SizedBox(height: 2),
                  Text('Day $days of 3',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
            TextButton(
              onPressed: () => _addToToday(context, ref),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text('Add to today',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.accent)),
            ),
            IconButton(
              tooltip: 'More options',
              onPressed: () => _showOptions(context, ref),
              icon: const Icon(Icons.more_vert_rounded,
                  size: 20, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // Takes the messenger (not a context): after Move / Let go this row is
  // removed from the list, so its own context is gone by then.
  void _say(ScaffoldMessengerState messenger, String text,
      {SnackBarAction? action}) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        backgroundColor: AppColors.surface,
        content: Text(text, style: AppTextStyles.bodyMedium),
        action: action,
      ));
  }

  Future<void> _addToToday(BuildContext context, WidgetRef ref) async {
    if (hasDuplicateTodayTask(ref.read(todayTasksProvider), task.title,
        excludeId: task.id)) {
      _say(ScaffoldMessenger.of(context),
          '“${task.title}” already exists for today');
      return;
    }
    await ref.read(tasksProvider.notifier).bringToToday(task.id);
  }

  Future<void> _moveToDate(BuildContext context, WidgetRef ref) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: today.add(const Duration(days: 1)),
      firstDate: today,
      lastDate: DateTime(today.year + 2),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: AppColors.accent,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !context.mounted) return;
    if (DateUtils.isSameDay(picked, today)) {
      await _addToToday(context, ref);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(tasksProvider.notifier).scheduleForDate(task.id, picked);
    _say(messenger, 'Moved to ${DateFormat('EEE, d MMM').format(picked)}');
  }

  Future<void> _letGo(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(tasksProvider.notifier);
    final removed = task;
    await notifier.deleteTask(task.id);
    _say(
      messenger,
      'Let go of “${removed.title}”',
      action: SnackBarAction(
        label: 'Undo',
        textColor: AppColors.accent,
        onPressed: () => notifier.addTask(removed),
      ),
    );
  }

  void _showOptions(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(task.title, style: AppTextStyles.headingSmall),
              ),
              ListTile(
                title: Text('Move to a date', style: AppTextStyles.bodyLarge),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _moveToDate(context, ref);
                },
              ),
              ListTile(
                title: Text('Let go',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.textSecondary)),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _letGo(context, ref);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
