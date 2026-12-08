import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';
import '../../shared/widgets/app_button.dart';

class NotificationPrefsScreen extends ConsumerStatefulWidget {
  const NotificationPrefsScreen({super.key});

  @override
  ConsumerState<NotificationPrefsScreen> createState() =>
      _NotificationPrefsScreenState();
}

class _NotificationPrefsScreenState
    extends ConsumerState<NotificationPrefsScreen> {
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late Set<int> _selectedDays;

  static const List<_DayChip> _days = [
    _DayChip(index: 1, label: 'Mon'),
    _DayChip(index: 2, label: 'Tue'),
    _DayChip(index: 3, label: 'Wed'),
    _DayChip(index: 4, label: 'Thu'),
    _DayChip(index: 5, label: 'Fri'),
    _DayChip(index: 6, label: 'Sat'),
    _DayChip(index: 7, label: 'Sun'),
  ];

  @override
  void initState() {
    super.initState();
    final s = ref.read(userSettingsProvider);
    _startTime = TimeOfDay(hour: s.notificationStartHour, minute: s.notificationStartMinute);
    _endTime = TimeOfDay(hour: s.notificationEndHour, minute: s.notificationEndMinute);
    _selectedDays = Set<int>.from(s.notificationDays);
  }

  void _toggleDay(int index) {
    setState(() {
      if (_selectedDays.contains(index)) {
        if (_selectedDays.length > 1) _selectedDays.remove(index);
      } else {
        _selectedDays.add(index);
      }
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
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
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  void _persist() {
    final n = ref.read(userSettingsProvider.notifier);
    n.setNotificationHours(
        _startTime.hour, _startTime.minute, _endTime.hour, _endTime.minute);
    n.setNotificationDays(Set<int>.from(_selectedDays));
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text,
          style: AppTextStyles.labelLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 48),

              Text(
                'When should we remind you?',
                style: AppTextStyles.headingMedium,
              )
                  .animate()
                  .fadeIn(delay: 0.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.12, end: 0, delay: 0.ms, duration: 250.ms, curve: Curves.easeInOut),

              const SizedBox(height: 36),

              _sectionLabel('Allowed hours')
                  .animate()
                  .fadeIn(delay: 80.ms, duration: 250.ms, curve: Curves.easeInOut),

              Row(
                children: [
                  Expanded(
                    child: _TimeBlock(
                      label: 'From',
                      time: _startTime.format(context),
                      onTap: () => _pickTime(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _TimeBlock(
                      label: 'Until',
                      time: _endTime.format(context),
                      onTap: () => _pickTime(isStart: false),
                    ),
                  ),
                ],
              )
                  .animate()
                  .fadeIn(delay: 140.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.10, end: 0, delay: 140.ms, duration: 250.ms, curve: Curves.easeInOut),

              const SizedBox(height: 32),

              _sectionLabel('Days')
                  .animate()
                  .fadeIn(delay: 200.ms, duration: 250.ms, curve: Curves.easeInOut),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: _days.map((day) {
                  final selected = _selectedDays.contains(day.index);
                  return GestureDetector(
                    onTap: () => _toggleDay(day.index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeInOut,
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? AppColors.accent : AppColors.border,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        day.label,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: selected ? AppColors.background : AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              )
                  .animate()
                  .fadeIn(delay: 260.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.10, end: 0, delay: 260.ms, duration: 250.ms, curve: Curves.easeInOut),

              const Spacer(),

              AppButton(
                label: 'Continue',
                fullWidth: true,
                onPressed: () {
                  _persist();
                  context.go('/onboarding/complete');
                },
              )
                  .animate()
                  .fadeIn(delay: 340.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.10, end: 0, delay: 340.ms, duration: 250.ms, curve: Curves.easeInOut),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  final String label;
  final String time;
  final VoidCallback onTap;

  const _TimeBlock({required this.label, required this.time, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted)),
            const SizedBox(height: 4),
            Text(time,
                style: AppTextStyles.bodyLarge.copyWith(color: AppColors.textPrimary)),
          ],
        ),
      ),
    );
  }
}

class _DayChip {
  final int index;
  final String label;
  const _DayChip({required this.index, required this.label});
}
