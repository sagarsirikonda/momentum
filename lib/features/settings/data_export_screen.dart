import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/routine_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/firestore_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';

class DataExportScreen extends ConsumerStatefulWidget {
  const DataExportScreen({super.key});

  @override
  ConsumerState<DataExportScreen> createState() => _DataExportScreenState();
}

class _DataExportScreenState extends ConsumerState<DataExportScreen> {
  bool _useCsv = true;
  _ExportState _exportState = _ExportState.idle;

  Future<void> _export() async {
    final uid = ref.read(currentUserProvider).value?.uid;
    if (uid == null || uid.isEmpty) {
      _showError('Sign in to export your data.');
      return;
    }

    setState(() => _exportState = _ExportState.loading);

    try {
      final results = await Future.wait([
        FirestoreService.instance.allTasks(uid),
        FirestoreService.instance.allRoutines(uid),
        FirestoreService.instance.allLogs(uid),
        FirestoreService.instance.getStreak(uid),
      ]);

      final tasks = results[0] as List<TaskModel>;
      final routines = results[1] as List<RoutineModel>;
      final logs = results[2] as List<DailyLog>;
      final streak = results[3] as dynamic; // StreakData

      final content =
          _useCsv ? _buildCsv(tasks, routines, logs, streak) : _buildJson(tasks, routines, logs, streak);

      final ext = _useCsv ? 'csv' : 'json';
      final mimeType = _useCsv ? 'text/csv' : 'application/json';
      final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/momentum_export_$dateStr.$ext');
      await file.writeAsString(content, encoding: utf8);

      if (!mounted) return;
      setState(() => _exportState = _ExportState.idle);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: mimeType)],
        subject: 'Momentum Export – $dateStr',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _exportState = _ExportState.idle);
        _showError('Export failed. Please try again.');
      }
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: AppTextStyles.bodyMedium),
        backgroundColor: AppColors.surfaceElevated,
      ),
    );
  }

  // ── CSV builder ──────────────────────────────────────────────────────────────

  String _buildCsv(List<TaskModel> tasks, List<RoutineModel> routines,
      List<DailyLog> logs, dynamic streak) {
    final buf = StringBuffer();
    final dateStr = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());

    buf.writeln('# MOMENTUM EXPORT');
    buf.writeln('# Exported: $dateStr');
    buf.writeln();

    // Tasks
    buf.writeln('## TASKS');
    buf.writeln('id,title,notes,effort,status,created,completed,carried_days,scheduled_date');
    for (final t in tasks) {
      buf.writeln([
        _esc(t.id),
        _esc(t.title),
        _esc(t.notes),
        _esc(t.effort.name),
        _esc(t.status.name),
        _esc(t.createdAt.toIso8601String()),
        _esc(t.completedAt?.toIso8601String()),
        _esc(t.carriedDays?.toString()),
        _esc(t.scheduledDate?.toIso8601String()),
      ].join(','));
    }
    buf.writeln();

    // Routines
    buf.writeln('## ROUTINES');
    buf.writeln('id,name,duration_hours,duration_minutes,planned_start,planned_end');
    for (final r in routines) {
      buf.writeln([
        _esc(r.id),
        _esc(r.name),
        r.durationHours.toString(),
        r.durationMinutes.toString(),
        _esc(r.plannedStart?.format()),
        _esc(r.plannedEnd?.format()),
      ].join(','));
    }
    buf.writeln();

    // Routine sessions (flattened from recentLogs)
    buf.writeln('## ROUTINE SESSIONS');
    buf.writeln('routine_id,routine_name,date,minutes_logged,actual_start,actual_end');
    for (final r in routines) {
      for (final log in r.recentLogs) {
        buf.writeln([
          _esc(r.id),
          _esc(r.name),
          _esc(DateFormat('yyyy-MM-dd').format(log.date)),
          log.minutesLogged.toString(),
          _esc(log.actualStart?.format()),
          _esc(log.actualEnd?.format()),
        ].join(','));
      }
    }
    buf.writeln();

    // Daily logs
    buf.writeln('## DAILY LOGS');
    buf.writeln('date,score,tasks_completed,tasks_total,routines_logged,routines_total,streak_day');
    for (final l in logs) {
      buf.writeln([
        _esc(l.date),
        l.score.toString(),
        l.tasksCompleted.toString(),
        l.tasks.length.toString(),
        l.routinesLogged.toString(),
        l.routines.length.toString(),
        l.streakDay.toString(),
      ].join(','));
    }
    buf.writeln();

    // Streak
    buf.writeln('## STREAK');
    buf.writeln('current,longest,last_active_date,is_paused');
    buf.writeln([
      streak.current.toString(),
      streak.longest.toString(),
      _esc(streak.lastActiveDate),
      streak.isPaused.toString(),
    ].join(','));

    return buf.toString();
  }

  // ── JSON builder ─────────────────────────────────────────────────────────────

  String _buildJson(List<TaskModel> tasks, List<RoutineModel> routines,
      List<DailyLog> logs, dynamic streak) {
    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'tasks': tasks
          .map((t) => {
                'id': t.id,
                'title': t.title,
                'notes': t.notes,
                'effort': t.effort.name,
                'status': t.status.name,
                'createdAt': t.createdAt.toIso8601String(),
                'completedAt': t.completedAt?.toIso8601String(),
                'carriedDays': t.carriedDays,
                'scheduledDate': t.scheduledDate?.toIso8601String(),
              })
          .toList(),
      'routines': routines
          .map((r) => {
                'id': r.id,
                'name': r.name,
                'durationHours': r.durationHours,
                'durationMinutes': r.durationMinutes,
                'plannedStart': r.plannedStart?.format(),
                'plannedEnd': r.plannedEnd?.format(),
                'sessions': r.recentLogs
                    .map((l) => {
                          'date': DateFormat('yyyy-MM-dd').format(l.date),
                          'minutesLogged': l.minutesLogged,
                          'actualStart': l.actualStart?.format(),
                          'actualEnd': l.actualEnd?.format(),
                        })
                    .toList(),
              })
          .toList(),
      'dailyLogs': logs
          .map((l) => {
                'date': l.date,
                'score': l.score,
                'tasksCompleted': l.tasksCompleted,
                'tasksTotal': l.tasks.length,
                'routinesLogged': l.routinesLogged,
                'routinesTotal': l.routines.length,
                'streakDay': l.streakDay,
              })
          .toList(),
      'streak': {
        'current': streak.current,
        'longest': streak.longest,
        'lastActiveDate': streak.lastActiveDate,
        'isPaused': streak.isPaused,
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  // Escape a value for CSV: wrap in quotes if it contains comma/quote/newline.
  String _esc(String? value) {
    if (value == null || value.isEmpty) return '';
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Export data',
          style: AppTextStyles.labelLarge.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // What's included
              Text("What's included", style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              const _IncludedItem(label: 'Tasks'),
              const _IncludedItem(label: 'Routine sessions'),
              const _IncludedItem(label: 'Daily logs & scores'),
              const _IncludedItem(label: 'Streak history'),
              const SizedBox(height: 28),

              // Export format
              Text('Export format', style: AppTextStyles.labelLarge),
              const SizedBox(height: 12),
              _FormatOption(
                label: 'CSV',
                sublabel: 'Spreadsheet-compatible',
                selected: _useCsv,
                onTap: () => setState(() => _useCsv = true),
              ),
              _FormatOption(
                label: 'JSON',
                sublabel: 'Structured data',
                selected: !_useCsv,
                onTap: () => setState(() => _useCsv = false),
              ),
              const SizedBox(height: 28),

              // Delivery
              Text('Delivery', style: AppTextStyles.headingSmall),
              const SizedBox(height: 8),
              Text(
                'Shared via system share sheet',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 28),

              const AppInfoCard(
                text:
                    'Your data is exported directly from your account and shared as a file from this device.',
                icon: Icons.info_outline_rounded,
              ),
              const SizedBox(height: 24),

              AppButton(
                label: _exportState == _ExportState.loading
                    ? 'Preparing...'
                    : 'Export data',
                fullWidth: true,
                isLoading: _exportState == _ExportState.loading,
                onPressed:
                    _exportState == _ExportState.idle ? _export : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ExportState { idle, loading }

// ── Supporting widgets ────────────────────────────────────────────────────────

class _IncludedItem extends StatelessWidget {
  final String label;

  const _IncludedItem({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 16,
            color: AppColors.accent,
          ),
          const SizedBox(width: 10),
          Text(label, style: AppTextStyles.bodyMedium),
        ],
      ),
    );
  }
}

class _FormatOption extends StatelessWidget {
  final String label;
  final String sublabel;
  final bool selected;
  final VoidCallback onTap;

  const _FormatOption({
    required this.label,
    required this.sublabel,
    required this.selected,
    required this.onTap,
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
                Text(
                  sublabel,
                  style: AppTextStyles.caption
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
