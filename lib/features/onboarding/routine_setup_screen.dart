import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/routine_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

class _RoutineBlock {
  String name = '';
  int durationHours = 0;
  int durationMinutes = 0;
  TimeOfDay? startTime;
  TimeOfDay? endTime;
}

class RoutineSetupScreen extends ConsumerStatefulWidget {
  const RoutineSetupScreen({super.key});

  @override
  ConsumerState<RoutineSetupScreen> createState() => _RoutineSetupScreenState();
}

class _RoutineSetupScreenState extends ConsumerState<RoutineSetupScreen> {
  final List<_RoutineBlock> _routines = [_RoutineBlock()];
  final List<TextEditingController> _nameControllers = [
    TextEditingController()
  ];

  static const List<int> _minuteOptions = [0, 5, 10, 15, 20, 25, 30, 45];

  @override
  void dispose() {
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addRoutine() {
    setState(() {
      _routines.add(_RoutineBlock());
      _nameControllers.add(TextEditingController());
    });
  }

  void _removeRoutine(int index) {
    setState(() {
      _routines.removeAt(index);
      _nameControllers[index].dispose();
      _nameControllers.removeAt(index);
    });
  }

  Future<void> _pickStartTime(int index) async {
    final initial = _routines[index].startTime ?? const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => _onboardingTimePickerTheme(ctx, child),
    );
    if (picked != null) setState(() => _routines[index].startTime = picked);
  }

  Future<void> _pickEndTime(int index) async {
    final initial = _routines[index].endTime ?? const TimeOfDay(hour: 9, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => _onboardingTimePickerTheme(ctx, child),
    );
    if (picked != null) setState(() => _routines[index].endTime = picked);
  }

  Widget _buildDurationDropdown({
    required String label,
    required int value,
    required List<int> items,
    required String Function(int) format,
    required ValueChanged<int?> onChanged,
  }) {
    return Expanded(
      child: AppDropdownField<int>(
        label: label,
        value: value,
        items: items
            .map((v) => DropdownMenuItem(value: v, child: Text(format(v))))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildRoutineBlock(int index) {
    final routine = _routines[index];
    final canRemove = _routines.length > 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: index label + remove button
          Row(
            children: [
              Text(
                'Routine ${index + 1}',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              if (canRemove)
                GestureDetector(
                  onTap: () => _removeRoutine(index),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Name field
          AppTextField(
            hint: 'e.g. Sleep, Work, Reading',
            controller: _nameControllers[index],
            onChanged: (v) => routine.name = v,
          ),

          const SizedBox(height: 12),

          // Duration row
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _buildDurationDropdown(
                label: 'Hours',
                value: routine.durationHours,
                items: List.generate(13, (i) => i),
                format: (v) => '$v hr',
                onChanged: (v) =>
                    setState(() => routine.durationHours = v ?? 0),
              ),
              const SizedBox(width: 12),
              _buildDurationDropdown(
                label: 'Minutes',
                value: routine.durationMinutes,
                items: _minuteOptions,
                format: (v) => '${v.toString().padLeft(2, '0')} min',
                onChanged: (v) =>
                    setState(() => routine.durationMinutes = v ?? 0),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Planned time label
          Text(
            'Planned time (optional)',
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 8),

          // Start time picker
          Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  'Start',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickStartTime(index),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: routine.startTime != null
                            ? AppColors.accent
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: routine.startTime != null
                              ? AppColors.accent
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          routine.startTime?.format(context) ?? 'Set time',
                          style: AppTextStyles.caption.copyWith(
                            color: routine.startTime != null
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // End time picker
          Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  'End',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickEndTime(index),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: routine.endTime != null
                            ? AppColors.accent
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: routine.endTime != null
                              ? AppColors.accent
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          routine.endTime?.format(context) ?? 'Set time',
                          style: AppTextStyles.caption.copyWith(
                            color: routine.endTime != null
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Scrollable content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 48),

                    // Title
                    Text(
                      'Plan your day',
                      style: AppTextStyles.headingLarge,
                    )
                        .animate()
                        .fadeIn(
                          delay: 0.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        )
                        .slideY(
                          begin: 0.12,
                          end: 0,
                          delay: 0.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        ),

                    const SizedBox(height: 8),

                    // Subtitle
                    Text(
                      'Define the routines that structure your time.',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    )
                        .animate()
                        .fadeIn(
                          delay: 80.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        )
                        .slideY(
                          begin: 0.12,
                          end: 0,
                          delay: 80.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        ),

                    const SizedBox(height: 28),

                    // Routine blocks
                    ...List.generate(
                      _routines.length,
                      (i) => _buildRoutineBlock(i)
                          .animate()
                          .fadeIn(
                            delay: Duration(milliseconds: 120 + i * 60),
                            duration: 250.ms,
                            curve: Curves.easeInOut,
                          )
                          .slideY(
                            begin: 0.10,
                            end: 0,
                            delay: Duration(milliseconds: 120 + i * 60),
                            duration: 250.ms,
                            curve: Curves.easeInOut,
                          ),
                    ),

                    // Add routine ghost button
                    AppButton.ghost(
                      label: '+ Add routine',
                      onPressed: _addRoutine,
                    ),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),

            // Sticky bottom Continue button
            Container(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 32),
              decoration: const BoxDecoration(
                color: AppColors.background,
                border: Border(
                  top: BorderSide(color: AppColors.border, width: 1),
                ),
              ),
              child: AppButton(
                label: 'Continue',
                fullWidth: true,
                onPressed: () async {
                  final router = GoRouter.of(context);
                  final notifier = ref.read(routinesProvider.notifier);
                  for (int i = 0; i < _routines.length; i++) {
                    final r = _routines[i];
                    final name = _nameControllers[i].text.trim();
                    if (name.isEmpty) continue;
                    await notifier.addRoutine(RoutineModel(
                      id: newId(),
                      name: name,
                      durationHours: r.durationHours,
                      durationMinutes: r.durationMinutes,
                      plannedStart: r.startTime != null
                          ? TimeOfDayModel(
                              hour: r.startTime!.hour,
                              minute: r.startTime!.minute)
                          : null,
                      plannedEnd: r.endTime != null
                          ? TimeOfDayModel(
                              hour: r.endTime!.hour,
                              minute: r.endTime!.minute)
                          : null,
                      createdAt: DateTime.now(),
                    ));
                  }
                  if (!mounted) return;
                  router.go('/onboarding/notification-prefs');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Time picker theme ────────────────────────────────────────────────────────

Widget _onboardingTimePickerTheme(BuildContext context, Widget? child) {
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
