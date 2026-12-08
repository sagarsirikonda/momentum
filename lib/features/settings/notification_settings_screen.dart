import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/user_settings_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  late bool _taskReminders;
  late bool _routineReminders;
  late bool _recoveryNotifications;
  late NotificationTone _tone;
  late bool _systemNotifications;
  late Set<int> _notificationDays;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  bool? _permissionGranted;
  static const _dayLabels = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
  static const _dayValues = [1, 2, 3, 4, 5, 6, 7];

  @override
  void initState() {
    super.initState();
    final s = ref.read(userSettingsProvider);
    _taskReminders = s.taskReminders;
    _routineReminders = s.routineReminders;
    _recoveryNotifications = s.recoveryNotifications;
    _tone = s.notificationTone;
    _systemNotifications = s.notificationsEnabled;
    _notificationDays = Set.from(s.notificationDays);
    _startTime = TimeOfDay(hour: s.notificationStartHour, minute: s.notificationStartMinute);
    _endTime = TimeOfDay(hour: s.notificationEndHour, minute: s.notificationEndMinute);
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final granted = await NotificationService.instance.isPermissionGranted();
    if (mounted) setState(() => _permissionGranted = granted);
  }

  Future<void> _requestPermission() async {
    await NotificationService.instance.requestPermission();
    await _checkPermission();
  }

  void _save() {
    final n = ref.read(userSettingsProvider.notifier);
    n.setNotificationDays(_notificationDays);
    n.setNotificationHours(_startTime.hour, _startTime.minute, _endTime.hour, _endTime.minute);
    n.setNotificationTone(_tone);
    if (_taskReminders != ref.read(userSettingsProvider).taskReminders) {
      n.toggleTaskReminders();
    }
    if (_routineReminders != ref.read(userSettingsProvider).routineReminders) {
      n.toggleRoutineReminders();
    }
    if (_recoveryNotifications !=
        ref.read(userSettingsProvider).recoveryNotifications) {
      n.toggleRecoveryNotifications();
    }
    if (_systemNotifications !=
        ref.read(userSettingsProvider).notificationsEnabled) {
      n.setNotificationsEnabled(_systemNotifications);
    }
  }

  Future<void> _pickHour({required bool isStart}) async {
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
    _save();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Permission banner ──────────────────────────────────────────
              if (_permissionGranted == false) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_off_outlined,
                          color: AppColors.error, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Notification permission not granted. Go to device Settings → Apps → Momentum → Notifications to enable it.',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.error),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: _requestPermission,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text('Grant',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.error)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // ── Active days ────────────────────────────────────────────────
              Text('Active days', style: AppTextStyles.labelLarge),
              const SizedBox(height: 4),
              Text(
                'Notifications only fire on selected days.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (i) {
                  final day = _dayValues[i];
                  final label = _dayLabels[i];
                  final selected = _notificationDays.contains(day);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (selected) {
                          if (_notificationDays.length > 1) {
                            _notificationDays.remove(day);
                          }
                        } else {
                          _notificationDays.add(day);
                        }
                      });
                      _save();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.accent
                            : AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color:
                              selected ? AppColors.accent : AppColors.border,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          label,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: selected
                                ? AppColors.background
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 32),

              // ── Active hours ───────────────────────────────────────────────
              Text('Active hours', style: AppTextStyles.labelLarge),
              const SizedBox(height: 4),
              Text(
                'Notifications only fire within this window.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _TimeBlock(
                      label: 'From',
                      time: _startTime.format(context),
                      onTap: () => _pickHour(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TimeBlock(
                      label: 'To',
                      time: _endTime.format(context),
                      onTap: () => _pickHour(isStart: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // ── Task reminders ─────────────────────────────────────────────
              Text('Task reminders', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              _SwitchRow(
                label: 'Task reminders',
                value: _taskReminders,
                onChanged: (v) {
                  setState(() => _taskReminders = v);
                  _save();
                },
              ),
              const SizedBox(height: 32),

              // ── Routine reminders ──────────────────────────────────────────
              Text('Routine reminders', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              _SwitchRow(
                label: 'Routine reminders',
                value: _routineReminders,
                onChanged: (v) {
                  setState(() => _routineReminders = v);
                  _save();
                },
              ),
              const SizedBox(height: 32),

              // ── Recovery notifications ─────────────────────────────────────
              Text('Recovery notifications', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              _SwitchRow(
                label: 'Recovery notifications',
                value: _recoveryNotifications,
                onChanged: (v) {
                  setState(() => _recoveryNotifications = v);
                  _save();
                },
              ),
              const SizedBox(height: 32),

              // ── Notification tone ──────────────────────────────────────────
              Text('Notification tone', style: AppTextStyles.labelLarge),
              const SizedBox(height: 4),
              Text(
                'Changes the wording of notifications.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              _RadioTile(
                label: 'Neutral',
                subtitle: 'Standard reminder wording',
                selected: _tone == NotificationTone.neutral,
                onTap: () {
                  setState(() => _tone = NotificationTone.neutral);
                  _save();
                },
              ),
              _RadioTile(
                label: 'Calm',
                subtitle: 'Gentle, low-pressure phrasing',
                selected: _tone == NotificationTone.calm,
                onTap: () {
                  setState(() => _tone = NotificationTone.calm);
                  _save();
                },
              ),
              _RadioTile(
                label: 'Firm',
                subtitle: 'Direct, action-focused phrasing',
                selected: _tone == NotificationTone.firm,
                onTap: () {
                  setState(() => _tone = NotificationTone.firm);
                  _save();
                },
              ),
              const SizedBox(height: 32),

              // ── System notifications ───────────────────────────────────────
              Text('System notifications', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              _SwitchRow(
                label: 'System notifications',
                value: _systemNotifications,
                onChanged: (v) {
                  setState(() => _systemNotifications = v);
                  _save();
                },
              ),
              const SizedBox(height: 24),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Time block ─────────────────────────────────────────────────────────────────

class _TimeBlock extends StatelessWidget {
  final String label;
  final String time;
  final VoidCallback onTap;

  const _TimeBlock({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style:
                  AppTextStyles.labelSmall.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Switch row ─────────────────────────────────────────────────────────────────

class _SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: AppTextStyles.bodyLarge)),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

// ── Radio tile ─────────────────────────────────────────────────────────────────

class _RadioTile extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RadioTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.accent : AppColors.border,
                  width: 1.5,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.accent,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.bodyLarge),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
