import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/routine_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

class EditRoutineScreen extends ConsumerStatefulWidget {
  final String routineId;

  const EditRoutineScreen({super.key, required this.routineId});

  @override
  ConsumerState<EditRoutineScreen> createState() => _EditRoutineScreenState();
}

class _EditRoutineScreenState extends ConsumerState<EditRoutineScreen> {
  late final TextEditingController _nameController;

  int _durationHours = 1;
  int _durationMinutes = 0;
  bool _setPlannedTime = false;
  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 9, minute: 0);
  Set<int> _activeDays = {1, 2, 3, 4, 5, 6, 7};
  bool _isSaving = false;
  bool _initialized = false;

  static const List<int> _minuteOptions = [0, 5, 10, 15, 20, 25, 30, 45];

  @override
  void dispose() {
    if (_initialized) _nameController.dispose();
    super.dispose();
  }

  void _initFrom(RoutineModel routine) {
    if (_initialized) return;
    _nameController = TextEditingController(text: routine.name);
    _nameController.addListener(() => setState(() {}));
    _durationHours = routine.durationHours;
    _durationMinutes = routine.durationMinutes;
    _setPlannedTime =
        routine.plannedStart != null && routine.plannedEnd != null;
    _startTime = TimeOfDay(
      hour: routine.plannedStart?.hour ?? 8,
      minute: routine.plannedStart?.minute ?? 0,
    );
    _endTime = TimeOfDay(
      hour: routine.plannedEnd?.hour ?? 9,
      minute: routine.plannedEnd?.minute ?? 0,
    );
    _activeDays = Set<int>.from(routine.activeDays);
    _initialized = true;
  }

  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime,
      builder: (ctx, child) => _routineTimePickerTheme(ctx, child),
    );
    if (picked != null) setState(() => _startTime = picked);
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime,
      builder: (ctx, child) => _routineTimePickerTheme(ctx, child),
    );
    if (picked != null) setState(() => _endTime = picked);
  }

  Future<void> _save(RoutineModel original) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    if (activeRoutineNamed(ref.read(routinesProvider), name,
            excludeId: original.id) !=
        null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('"$name" already exists')));
      return;
    }

    setState(() => _isSaving = true);

    try {
      final updated = original.copyWith(
        name: name,
        durationHours: _durationHours,
        durationMinutes: _durationMinutes,
        plannedStart: _setPlannedTime
            ? TimeOfDayModel(hour: _startTime.hour, minute: _startTime.minute)
            : null,
        plannedEnd: _setPlannedTime
            ? TimeOfDayModel(hour: _endTime.hour, minute: _endTime.minute)
            : null,
        activeDays: _activeDays,
      );

      ref.read(routinesProvider.notifier).updateRoutine(updated);

      try {
        await NotificationService.instance.cancelRoutineReminder(original.id);
        await NotificationService.instance.scheduleRoutineReminder(
          updated,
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

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text('Delete routine?', style: AppTextStyles.headingSmall),
        content: Text(
          'It will be removed from Today and your score. Its history is '
          'kept: add a routine with the same name later to continue it.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      ref.read(routinesProvider.notifier).deleteRoutine(widget.routineId);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final routines = ref.watch(routinesProvider);
    final routine = routines.where((r) => r.id == widget.routineId).firstOrNull;

    if (routine == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded,
                color: AppColors.textPrimary),
            onPressed: () => Navigator.of(context).pop(),
          ),
          elevation: 0,
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Routine not found', style: AppTextStyles.headingMedium),
                const SizedBox(height: 20),
                AppButton.ghost(
                  label: 'Go back',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    _initFrom(routine);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Edit routine', style: AppTextStyles.headingSmall),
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

              // Save / Cancel row
              Row(
                children: [
                  AppButton.ghost(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Save routine',
                      fullWidth: true,
                      isLoading: _isSaving,
                      onPressed: _nameController.text.trim().isEmpty
                          ? null
                          : () => _save(routine),
                    ),
                  ),
                ],
              ).animate().fadeIn(duration: 200.ms, delay: 100.ms),

              const SizedBox(height: 16),

              // Delete button
              AppButton(
                label: 'Delete routine',
                variant: AppButtonVariant.danger,
                fullWidth: true,
                onPressed: _confirmDelete,
              ).animate().fadeIn(duration: 200.ms, delay: 120.ms),

              const SizedBox(height: 8),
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

Widget _routineTimePickerTheme(BuildContext context, Widget? child) {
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
