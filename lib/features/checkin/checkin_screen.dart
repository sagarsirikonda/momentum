import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_components.dart';
import '../../core/utils/momentum_day.dart';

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
      final day = momentumToday(now);
      final yLog =
          logs[_dayKey.format(DateTime(day.year, day.month, day.day - 1))];
      title = _greeting(now);
      subtitle = DateFormat('EEEE, d MMMM').format(momentumToday(now));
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
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
                children: [
                  Text(title, style: AppTextStyles.displayMedium),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary)),

                  _SectionLabel(summaryLabel),
                  GroupCard(
                    tone: GroupTone.raised,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    children: [
                      for (final (label, value) in summary)
                        _ValueRow(label: label, value: value),
                    ],
                  ),

                  if (carried.isNotEmpty) ...[
                    const _SectionLabel('Carried over'),
                    GroupCard(
                      padding: const EdgeInsets.only(left: 18, right: 4),
                      children: [for (final t in carried) _CarriedRow(task: t)],
                    ),
                  ],

                  if (recovery.isNotEmpty) ...[
                    const _SectionLabel('Recovery · waiting on Today'),
                    GroupCard(
                      tone: GroupTone.violet,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      children: [
                        for (final r in recovery)
                          _InfoRow(
                            title: r.title,
                            detail: switch (_titleOf(tasks, r.sourceTaskId)) {
                              final src? => 'For “$src”',
                              null => 'Waiting on Today',
                            },
                            trailing: '+${r.points}',
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: AppButton(
                label: 'Go to today',
                fullWidth: true,
                // Close back to Today (it was opened from there); fall back to
                // a fresh Today if the check-in was reached some other way.
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/home'),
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
      padding: const EdgeInsets.only(top: 28, bottom: 10),
      child: Text(text,
          style: AppTextStyles.labelMedium
              .copyWith(color: AppColors.textSecondary)),
    );
  }
}

class _ValueRow extends StatelessWidget {
  final String label;
  final String value;

  const _ValueRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary)),
          ),
          Text(value,
              style: AppTextStyles.headingSmall.copyWith(fontSize: 16)),
        ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: AppTextStyles.bodyLarge
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(detail, style: AppTextStyles.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AppTag(trailing, tone: TagTone.violet, pill: true),
        ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title,
                    style: AppTextStyles.bodyLarge
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text('Day $days of 3',
                    style: AppTextStyles.bodySmall.copyWith(
                        color: days >= 2
                            ? AppColors.warning
                            : AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 38,
            child: OutlinedButton(
              onPressed: () => _addToToday(context, ref),
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.accentWash,
                side: const BorderSide(color: AppColors.accentBorder),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control)),
              ),
              child: Text('Add to today',
                  style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.accentSoftText,
                      fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton(
            tooltip: 'More options',
            onPressed: () => _showOptions(context, ref),
            icon: const Icon(Icons.more_vert_rounded,
                size: 20, color: AppColors.textSecondary),
          ),
        ],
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
        content: Text(text),
        action: action,
        // A bar with a button (Undo) would otherwise stay until dismissed.
        persist: false,
        duration: const Duration(seconds: 3),
        dismissDirection: DismissDirection.horizontal,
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
    final today = momentumToday();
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
        onPressed: () => notifier.restoreTask(removed),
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
