import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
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
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledDate ?? tomorrow,
      firstDate: tomorrow,
      lastDate: DateTime(now.year + 2),
      builder: (context, child) => _datePickerTheme(context, child),
    );
    if (picked != null) setState(() => _scheduledDate = picked);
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

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    setState(() => _isSaving = true);

    try {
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
      );

      ref.read(tasksProvider.notifier).addTask(task);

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

              // Add to today toggle
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Add to today', style: AppTextStyles.labelLarge),
                        Switch(
                          value: _addToday,
                          onChanged: (v) => setState(() {
                            _addToday = v;
                            if (v) _scheduledDate = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _addToday
                          ? 'This task will appear in today\'s list.'
                          : 'Schedule this task for a future date.',
                      style: AppTextStyles.caption,
                    ),
                    // Date picker row when not adding today
                    if (!_addToday) ...[
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: _pickScheduledDate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: _scheduledDate != null
                                  ? AppColors.accent
                                  : AppColors.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: _scheduledDate != null
                                    ? AppColors.accent
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _scheduledDate != null
                                    ? DateFormat('EEE, MMM d')
                                        .format(_scheduledDate!)
                                    : 'Select date',
                                style: AppTextStyles.labelMedium.copyWith(
                                  color: _scheduledDate != null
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
                    ],
                  ],
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 100.ms),

              const SizedBox(height: 16),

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
                            borderRadius: BorderRadius.circular(4),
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
                      ],
                    ],
                  ],
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 120.ms),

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
                      label: 'Save task',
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.15)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: selected ? AppColors.accent : AppColors.textSecondary,
          ),
        ),
      ),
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
