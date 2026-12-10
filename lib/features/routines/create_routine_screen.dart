import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/routine_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

class CreateRoutineScreen extends ConsumerStatefulWidget {
  const CreateRoutineScreen({super.key});

  @override
  ConsumerState<CreateRoutineScreen> createState() =>
      _CreateRoutineScreenState();
}

class _CreateRoutineScreenState extends ConsumerState<CreateRoutineScreen> {
  final _nameController = TextEditingController();

  int _durationHours = 1;
  int _durationMinutes = 0;
  bool _setPlannedTime = false;
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 9, minute: 0);
  Set<int> _activeDays = {1, 2, 3, 4, 5, 6, 7};
  bool _isSaving = false;

  static const List<int> _minuteOptions = [0, 5, 10, 15, 20, 25, 30, 45];

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
      builder: (ctx, child) => _createRoutineTimePickerTheme(ctx, child),
    );
    if (picked != null) setState(() => _startTime = picked);
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
      builder: (ctx, child) => _createRoutineTimePickerTheme(ctx, child),
    );
    if (picked != null) setState(() => _endTime = picked);
  }

  /// Asks whether to continue a deleted routine with the same name.
  /// true = continue its history, false = start fresh, null = cancelled.
  Future<bool?> _askContinue(RoutineModel old) {
    final sessions = old.recentLogs.length;
    final last = old.recentLogs.isEmpty
        ? null
        : old.recentLogs
            .map((l) => l.date)
            .reduce((a, b) => a.isAfter(b) ? a : b);
    final detail = sessions == 0
        ? 'no sessions logged'
        : '$sessions ${sessions == 1 ? 'session' : 'sessions'}, '
            'last on ${DateFormat('d MMM').format(last!)}';
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text('Continue "${old.name}"?', style: AppTextStyles.headingSmall),
        content: Text(
          'You had a routine called "${old.name}" ($detail). '
          'Continue its history, or start fresh as a new routine?',
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Start fresh',
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Continue its history',
                style: AppTextStyles.labelMedium
                    .copyWith(color: AppColors.accentText)),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    if (activeRoutineNamed(ref.read(routinesProvider), name) != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('"$name" already exists')));
      return;
    }
    final archived = archivedRoutineNamed(name);
    bool continueHistory = false;
    if (archived != null) {
      final choice = await _askContinue(archived);
      if (choice == null || !mounted) return;
      continueHistory = choice;
    }

    setState(() => _isSaving = true);

    try {
      var routine = RoutineModel(
        id: const Uuid().v4(),
        name: name,
        durationHours: _durationHours,
        durationMinutes: _durationMinutes,
        plannedStart: _setPlannedTime
            ? TimeOfDayModel(hour: _startTime.hour, minute: _startTime.minute)
            : null,
        plannedEnd: _setPlannedTime
            ? TimeOfDayModel(hour: _endTime.hour, minute: _endTime.minute)
            : null,
        createdAt: DateTime.now(),
        activeDays: _activeDays,
      );

      if (continueHistory) {
        routine = await ref
                .read(routinesProvider.notifier)
                .continueRoutine(archived!.id, routine) ??
            routine;
      } else {
        await ref.read(routinesProvider.notifier).addRoutine(routine);
      }

      try {
        await NotificationService.instance.scheduleRoutineReminder(
          routine,
          ref.read(userSettingsProvider),
        );
      } catch (_) {}
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('New routine', style: AppTextStyles.headingSmall),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Name field
              AppTextField(
                label: 'Routine name',
                hint: 'e.g. Sleep, Work, Reading',
                controller: _nameController,
                autofocus: true,
                helperText:
                    'A routine is a block of time you want to reserve in your day.',
              ).animate().fadeIn(duration: 200.ms),

              const SizedBox(height: 28),

              // Duration row
              Text(
                'Time to spend',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 40.ms),

              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: _StyledDropdown<int>(
                      label: 'Hours',
                      selectedValue: _durationHours,
                      items: List.generate(
                        13,
                        (i) => DropdownMenuItem(
                          value: i,
                          child: Text('$i h'),
                        ),
                      ),
                      onChanged: (v) => setState(() => _durationHours = v ?? 0),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StyledDropdown<int>(
                      label: 'Minutes',
                      selectedValue: _durationMinutes,
                      items: _minuteOptions
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text('$m m'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _durationMinutes = v ?? 0),
                    ),
                  ),
                ],
              ).animate().fadeIn(duration: 200.ms, delay: 60.ms),

              const SizedBox(height: 24),

              // Planned time toggle
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Set a planned time', style: AppTextStyles.labelLarge),
                    Switch(
                      value: _setPlannedTime,
                      onChanged: (v) => setState(() => _setPlannedTime = v),
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 80.ms),

              // Planned time pickers
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 220),
                crossFadeState: _setPlannedTime
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox.shrink(),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Planned start',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _pickStartTime,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.accent),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.access_time_rounded,
                                  size: 16, color: AppColors.accent),
                              const SizedBox(width: 8),
                              Text(_startTime.format(context),
                                  style: AppTextStyles.labelMedium),
                              const Spacer(),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 18, color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Planned end',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _pickEndTime,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.accent),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.access_time_rounded,
                                  size: 16, color: AppColors.accent),
                              const SizedBox(width: 8),
                              Text(_endTime.format(context),
                                  style: AppTextStyles.labelMedium),
                              const Spacer(),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 18, color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Active days
              Text(
                'Active days',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ).animate().fadeIn(duration: 200.ms, delay: 90.ms),
              const SizedBox(height: 10),
              _RoutineWeekdayPicker(
                selected: _activeDays,
                onChanged: (days) => setState(() => _activeDays = days),
              ).animate().fadeIn(duration: 200.ms, delay: 90.ms),

              const SizedBox(height: 32),

              // Save button
              AppButton(
                label: 'Save routine',
                fullWidth: true,
                isLoading: _isSaving,
                onPressed: _nameController.text.trim().isEmpty ? null : _save,
              ).animate().fadeIn(duration: 200.ms, delay: 100.ms),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Routine Weekday Picker ───────────────────────────────────────────────────

class _RoutineWeekdayPicker extends StatelessWidget {
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  const _RoutineWeekdayPicker({
    required this.selected,
    required this.onChanged,
  });

  static const _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final day = i + 1;
        final isOn = selected.contains(day);
        return GestureDetector(
          onTap: () {
            final next = Set<int>.from(selected);
            if (isOn && next.length > 1) {
              next.remove(day);
            } else {
              next.add(day);
            }
            onChanged(next);
          },
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isOn ? AppColors.accent : AppColors.surface,
              border: Border.all(
                color: isOn ? AppColors.accent : AppColors.border,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              _labels[i],
              style: AppTextStyles.labelSmall.copyWith(
                color: isOn ? AppColors.background : AppColors.textSecondary,
                fontWeight: isOn ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ── Time picker theme ────────────────────────────────────────────────────────

Widget _createRoutineTimePickerTheme(BuildContext context, Widget? child) {
  return Theme(
    data: Theme.of(context).copyWith(
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        onPrimary: AppColors.textPrimary,
        surface: AppColors.surfaceElevated,
        onSurface: AppColors.textPrimary,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accent),
      ),
    ),
    child: child!,
  );
}

// ── Styled Dropdown ──────────────────────────────────────────────────────────

class _StyledDropdown<T> extends StatelessWidget {
  final String label;
  final T selectedValue;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _StyledDropdown({
    required this.label,
    required this.selectedValue,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.labelSmall,
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<T>(
          // ignore: deprecated_member_use
          value: selectedValue,
          items: items,
          onChanged: onChanged,
          dropdownColor: AppColors.surface,
          style: AppTextStyles.bodyMedium,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              color: AppColors.textSecondary, size: 18),
          decoration: InputDecoration(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
            ),
            filled: true,
            fillColor: AppColors.surface,
          ),
        ),
      ],
    );
  }
}
