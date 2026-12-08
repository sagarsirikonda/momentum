import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/repeat_template_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

class TaskCreationScreen extends ConsumerStatefulWidget {
  const TaskCreationScreen({super.key});

  @override
  ConsumerState<TaskCreationScreen> createState() =>
      _TaskCreationScreenState();
}

class _TaskCreationScreenState extends ConsumerState<TaskCreationScreen> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  TaskEffort _effort = TaskEffort.medium;
  bool _addToday = true;
  DateTime? _scheduledDate;
  bool _hasReminder = false;
  TimeOfDay? _reminderTime;
  bool _isSaving = false;
  bool _repeat = false;
  RepeatSchedule _repeatSchedule = RepeatSchedule.daily;
  Set<int> _repeatWeekdays = {};

  @override
  void initState() {
    super.initState();
    _titleController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickScheduledDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    // Today is selectable so an accidental "Add to today" untick can be undone.
    // initialDate must not be before firstDate, so clamp older dates.
    final current = _scheduledDate;
    final initial =
        current != null && !current.isBefore(today) ? current : tomorrow;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 2),
      builder: (context, child) => _datePickerTheme(context, child),
    );
    if (picked == null) return;
    setState(() {
      if (DateUtils.isSameDay(picked, today)) {
        // Picking today is the same as "Add to today".
        _addToday = true;
        _scheduledDate = null;
      } else {
        _scheduledDate = picked;
      }
    });
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime ?? TimeOfDay.now(),
      builder: (context, child) => _timePickerTheme(context, child),
    );
    if (picked != null) setState(() => _reminderTime = picked);
  }

  DateTime? _resolveReminderAt() {
    if (!_hasReminder || _reminderTime == null) return null;

    final now = DateTime.now();

    if (_addToday) {
      return DateTime(
          now.year, now.month, now.day, _reminderTime!.hour, _reminderTime!.minute);
    } else {
      final base = _scheduledDate ?? DateTime(now.year, now.month, now.day + 1);
      return DateTime(base.year, base.month, base.day,
          _reminderTime!.hour, _reminderTime!.minute);
    }
  }

  void _showDuplicateMessage(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.surface,
        content: Text('"$title" already exists for today',
            style: AppTextStyles.bodyMedium),
      ),
    );
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final now = DateTime.now();
    final isForToday = _addToday ||
        (_scheduledDate != null && DateUtils.isSameDay(_scheduledDate, now));
    if (isForToday &&
        hasDuplicateTodayTask(ref.read(todayTasksProvider), title)) {
      _showDuplicateMessage(title);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final templateId = _repeat ? const Uuid().v4() : null;

      final task = TaskModel(
        id: const Uuid().v4(),
        title: title,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        effort: _effort,
        status: TaskStatus.pending,
        addedToday: _addToday,
        createdAt: DateTime.now(),
        scheduledDate: _addToday ? null : _scheduledDate,
        reminderAt: _resolveReminderAt(),
        templateId: templateId,
      );

      ref.read(tasksProvider.notifier).addTask(task);

      if (_repeat) {
        final template = RepeatTemplate(
          id: templateId!,
          title: title,
          notes: task.notes,
          effort: _effort,
          schedule: _repeatSchedule,
          weekdays: Set<int>.from(_repeatWeekdays),
          createdAt: DateTime.now(),
          reminderHour: _reminderTime?.hour,
          reminderMinute: _reminderTime?.minute,
        );
        await ref.read(repeatTemplatesProvider.notifier).addTemplate(template);
        // Mark today as already accepted so the template doesn't show a
        // duplicate suggestion on the same day the task was created.
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        await HiveService.instance
            .saveSuggestionDecision(today, template.id, 'accepted');
        ref.read(todaySuggestionStateProvider.notifier).update(
            (s) => {...s, template.id: 'accepted'});
      }

      try {
        final reminderAt = task.reminderAt;
        if (reminderAt != null && !reminderAt.isBefore(DateTime.now())) {
          final err = await NotificationService.instance
              .scheduleTaskReminder(task, ref.read(userSettingsProvider));
          if (err != null && err.isNotEmpty && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Reminder could not be scheduled'),
                duration: Duration(seconds: 5),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } catch (_) {
        // Notification failure must not block saving the task
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _titleController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('New task', style: AppTextStyles.headingSmall),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              AppTextField(
                label: 'Task title',
                hint: 'What do you need to do?',
                controller: _titleController,
                autofocus: true,
              ).animate().fadeIn(duration: 200.ms),

              const SizedBox(height: 20),

              // Notes
              AppTextField(
                label: 'Notes',
                hint: 'Optional details...',
                controller: _notesController,
                maxLines: 3,
              ).animate().fadeIn(duration: 200.ms, delay: 40.ms),

              const SizedBox(height: 24),

              // Effort
              Text('Effort required',
                      style: AppTextStyles.labelMedium
                          .copyWith(color: AppColors.textSecondary))
                  .animate()
                  .fadeIn(duration: 200.ms, delay: 60.ms),
              const SizedBox(height: 10),
              Row(
                children: [
                  _EffortChip(
                    label: 'Low',
                    selected: _effort == TaskEffort.low,
                    onTap: () => setState(() => _effort = TaskEffort.low),
                  ),
                  const SizedBox(width: 8),
                  _EffortChip(
                    label: 'Medium',
                    selected: _effort == TaskEffort.medium,
                    onTap: () =>
                        setState(() => _effort = TaskEffort.medium),
                  ),
                  const SizedBox(width: 8),
                  _EffortChip(
                    label: 'High',
                    selected: _effort == TaskEffort.high,
                    onTap: () => setState(() => _effort = TaskEffort.high),
                  ),
                ],
              ).animate().fadeIn(duration: 200.ms, delay: 80.ms),

              const SizedBox(height: 24),

              // When: today, tomorrow, or a picked date. Same values as the
              // old "Add to today" switch + date picker.
              Text('When',
                  style: AppTextStyles.labelMedium
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ChoicePill(
                    label: 'Today',
                    selected: _addToday,
                    onTap: () => setState(() {
                      _addToday = true;
                      _scheduledDate = null;
                    }),
                  ),
                  _ChoicePill(
                    label: 'Tomorrow',
                    selected: !_addToday && _isTomorrow(_scheduledDate),
                    onTap: () => setState(() {
                      final n = DateTime.now();
                      _addToday = false;
                      _scheduledDate = DateTime(n.year, n.month, n.day + 1);
                    }),
                  ),
                  _ChoicePill(
                    icon: Icons.calendar_today_rounded,
                    label: !_addToday &&
                            _scheduledDate != null &&
                            !_isTomorrow(_scheduledDate)
                        ? DateFormat('EEE, d MMM').format(_scheduledDate!)
                        : 'Pick date',
                    selected: !_addToday &&
                        _scheduledDate != null &&
                        !_isTomorrow(_scheduledDate),
                    onTap: _pickScheduledDate,
                  ),
                ],
              ).animate().fadeIn(duration: 200.ms, delay: 100.ms),

              const SizedBox(height: 24),

              // Reminder section
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Task reminder', style: AppTextStyles.labelLarge),
                        Switch(
                          value: _hasReminder,
                          onChanged: (v) => setState(() {
                            _hasReminder = v;
                            if (!v) _reminderTime = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Get a notification at your chosen time.',
                      style: AppTextStyles.caption,
                    ),
                    if (_hasReminder) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: _pickReminderTime,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(AppRadii.control),
                            border: Border.all(
                              color: _reminderTime != null
                                  ? AppColors.accent
                                  : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.alarm_rounded,
                                size: 16,
                                color: _reminderTime != null
                                    ? AppColors.accent
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _reminderTime != null
                                    ? _reminderTime!.format(context)
                                    : 'Select time',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: _reminderTime != null
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const Spacer(),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 18, color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                      if (_reminderTime != null) ...[
                        const SizedBox(height: 8),
                        Builder(builder: (context) {
                          final hint = _buildReminderHint();
                          final isPast = _resolveReminderAt()
                                  ?.isBefore(DateTime.now()) ??
                              false;
                          return Text(
                            hint,
                            style: AppTextStyles.caption.copyWith(
                              color: isPast
                                  ? AppColors.warning
                                  : AppColors.accent,
                            ),
                          );
                        }),
                        if (_effort != TaskEffort.low) ...[
                          const SizedBox(height: 4),
                          Text(
                            _effort == TaskEffort.medium
                                ? 'Repeats at +15m and +45m if not completed'
                                : 'Repeats at +10m, +30m, and +60m if not completed',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 120.ms),

              const SizedBox(height: 16),

              // Repeat section
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Repeat this task',
                            style: AppTextStyles.labelLarge),
                        Switch(
                          value: _repeat,
                          onChanged: (v) => setState(() => _repeat = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Creates a daily suggestion template.',
                      style: AppTextStyles.caption,
                    ),
                    if (_repeat) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _RepeatChip(
                            label: 'Daily',
                            selected:
                                _repeatSchedule == RepeatSchedule.daily,
                            onTap: () => setState(() {
                              _repeatSchedule = RepeatSchedule.daily;
                              _repeatWeekdays = {};
                            }),
                          ),
                          const SizedBox(width: 8),
                          _RepeatChip(
                            label: 'Select days',
                            selected: _repeatSchedule ==
                                RepeatSchedule.weekdays,
                            onTap: () => setState(() =>
                                _repeatSchedule = RepeatSchedule.weekdays),
                          ),
                        ],
                      ),
                      if (_repeatSchedule == RepeatSchedule.weekdays) ...[
                        const SizedBox(height: 12),
                        _WeekdayPicker(
                          selected: _repeatWeekdays,
                          onChanged: (days) =>
                              setState(() => _repeatWeekdays = days),
                        ),
                      ],
                    ],
                  ],
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 130.ms),

              const SizedBox(height: 32),

              // Buttons
              Row(
                children: [
                  AppButton.ghost(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Add task',
                      fullWidth: true,
                      isLoading: _isSaving,
                      onPressed: canSave ? _save : null,
                    ),
                  ),
                ],
              ).animate().fadeIn(duration: 200.ms, delay: 140.ms),
            ],
          ),
        ),
      ),
    );
  }

  String _buildReminderHint() {
    final resolved = _resolveReminderAt();
    if (resolved == null) return '';
    final now = DateTime.now();
    if (resolved.isBefore(now)) {
      return 'This time has already passed today — update it to get a reminder';
    }
    final isToday = resolved.year == now.year &&
        resolved.month == now.month &&
        resolved.day == now.day;
    final isTomorrow = resolved.difference(DateTime(now.year, now.month, now.day)).inDays == 1;
    if (isToday) return 'Reminder set for today at ${_reminderTime!.format(context)}';
    if (isTomorrow) return 'Reminder set for tomorrow at ${_reminderTime!.format(context)}';
    return 'Reminder set for ${DateFormat('EEE, MMM d').format(resolved)} at ${_reminderTime!.format(context)}';
  }
}

// ── Reusable card wrapper ────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.cardLarge),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

// ── Effort Chip ──────────────────────────────────────────────────────────────

class _EffortChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _EffortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.accentWash : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.control),
            border: Border.all(
              color: selected ? AppColors.accentBorder : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.labelLarge.copyWith(
              color: selected
                  ? AppColors.accentSoftText
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Repeat helpers ────────────────────────────────────────────────────────────

class _RepeatChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RepeatChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accentWash
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelSmall.copyWith(
            color: selected ? AppColors.accentSoftText : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _WeekdayPicker extends StatelessWidget {
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  static const _labels = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  const _WeekdayPicker({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final day = i + 1;
        final isSelected = selected.contains(day);
        return GestureDetector(
          onTap: () {
            final updated = Set<int>.from(selected);
            if (isSelected) {
              updated.remove(day);
            } else {
              updated.add(day);
            }
            onChanged(updated);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isSelected ? AppColors.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(
                color: isSelected ? AppColors.accent : AppColors.border,
              ),
            ),
            child: Center(
              child: Text(
                _labels[i],
                style: AppTextStyles.labelSmall.copyWith(
                  color: isSelected
                      ? AppColors.onAccent
                      : AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ── Theme helpers ────────────────────────────────────────────────────────────

Widget _datePickerTheme(BuildContext context, Widget? child) {
  return Theme(
    data: Theme.of(context).copyWith(
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
      ),
    ),
    child: child!,
  );
}

Widget _timePickerTheme(BuildContext context, Widget? child) {
  return Theme(
    data: Theme.of(context).copyWith(
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
      ),
    ),
    child: child!,
  );
}

// ── When pills ────────────────────────────────────────────────────────────────

bool _isTomorrow(DateTime? d) {
  if (d == null) return false;
  final n = DateTime.now();
  return DateUtils.isSameDay(d, DateTime(n.year, n.month, n.day + 1));
}

class _ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.accentSoftText : AppColors.textSecondary;
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          color: selected ? AppColors.accentWash : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
              color: selected ? AppColors.accentBorder : AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: 7),
                ],
                Text(label,
                    style: AppTextStyles.labelLarge.copyWith(color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
