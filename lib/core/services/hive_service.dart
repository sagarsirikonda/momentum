import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/daily_log_model.dart';
import '../models/recovery_task_model.dart';
import '../models/repeat_template_model.dart';
import '../models/routine_model.dart';
import '../models/streak_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';

class HiveService {
  HiveService._();
  static final HiveService instance = HiveService._();

  late Box<String> _tasks;
  late Box<String> _routines;
  late Box<String> _streak;
  late Box<String> _settings;
  late Box<String> _logs;
  late Box<String> _meta;
  late Box<String> _recovery;
  late Box<String> _templates;

  Future<void> openBoxes() async {
    _tasks = await Hive.openBox<String>('tasks');
    _routines = await Hive.openBox<String>('routines');
    _streak = await Hive.openBox<String>('streak');
    _settings = await Hive.openBox<String>('settings');
    _logs = await Hive.openBox<String>('logs');
    _meta = await Hive.openBox<String>('meta');
    _recovery = await Hive.openBox<String>('recovery');
    _templates = await Hive.openBox<String>('repeat_templates');
  }

  bool get isEmpty => _tasks.isEmpty && _routines.isEmpty && _streak.isEmpty;

  // ── Tasks ────────────────────────────────────────────────────────────────────

  List<TaskModel> getTasks() {
    return _tasks.values
        .map((j) => TaskModel.fromJson(jsonDecode(j) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> saveTask(TaskModel task) =>
      _tasks.put(task.id, jsonEncode(task.toJson()));

  Future<void> deleteTask(String id) => _tasks.delete(id);

  Future<void> clearTasks() => _tasks.clear();

  // ── Routines ─────────────────────────────────────────────────────────────────

  /// Active routines. Deleted (archived) ones are left out unless
  /// [includeArchived] — sync needs them so their history is backed up.
  List<RoutineModel> getRoutines({bool includeArchived = false}) {
    return _routines.values
        .map(
            (j) => RoutineModel.fromJson(jsonDecode(j) as Map<String, dynamic>))
        .where((r) => includeArchived || !r.isArchived)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  List<RoutineModel> getArchivedRoutines() =>
      getRoutines(includeArchived: true).where((r) => r.isArchived).toList();

  Future<void> saveRoutine(RoutineModel routine) =>
      _routines.put(routine.id, jsonEncode(routine.toJson()));

  Future<void> deleteRoutine(String id) => _routines.delete(id);

  Future<void> clearRoutines() => _routines.clear();

  // ── Streak ───────────────────────────────────────────────────────────────────

  StreakData? getStreak() {
    final j = _streak.get('data');
    if (j == null) return null;
    return StreakData.fromJson(jsonDecode(j) as Map<String, dynamic>);
  }

  Future<void> saveStreak(StreakData streak) =>
      _streak.put('data', jsonEncode(streak.toJson()));

  // ── Settings ─────────────────────────────────────────────────────────────────

  UserSettings? getSettings() {
    final j = _settings.get('data');
    if (j == null) return null;
    return UserSettings.fromJson(jsonDecode(j) as Map<String, dynamic>);
  }

  Future<void> saveSettings(UserSettings settings) =>
      _settings.put('data', jsonEncode(settings.toJson()));

  // ── Daily Logs ───────────────────────────────────────────────────────────────

  DailyLog? getLog(String date) {
    final j = _logs.get(date);
    if (j == null) return null;
    return DailyLog.fromJson(jsonDecode(j) as Map<String, dynamic>);
  }

  Future<void> saveLog(DailyLog log) =>
      _logs.put(log.date, jsonEncode(log.toJson()));

  List<DailyLog> getAllLogs() {
    return _logs.values
        .map((j) => DailyLog.fromJson(jsonDecode(j) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  Future<void> clearLogs() => _logs.clear();

  // ── Meta ─────────────────────────────────────────────────────────────────────

  DateTime? getLastSyncAt() {
    final iso = _meta.get('lastSyncAt');
    if (iso == null) return null;
    return DateTime.tryParse(iso);
  }

  Future<void> setLastSyncAt(DateTime dt) =>
      _meta.put('lastSyncAt', dt.toIso8601String());

  // ── Recovery Tasks ───────────────────────────────────────────────────────────

  List<RecoveryTask> getRecoveryTasks() {
    return _recovery.values
        .map(
            (j) => RecoveryTask.fromJson(jsonDecode(j) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.assignedDate.compareTo(b.assignedDate));
  }

  Future<void> saveRecoveryTask(RecoveryTask task) =>
      _recovery.put(task.id, jsonEncode(task.toJson()));

  Future<void> deleteRecoveryTask(String id) => _recovery.delete(id);

  Future<void> clearRecoveryTasks() => _recovery.clear();

  // ── Repeat Templates ─────────────────────────────────────────────────────────

  List<RepeatTemplate> getRepeatTemplates() {
    return _templates.values
        .map((j) =>
            RepeatTemplate.fromJson(jsonDecode(j) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> saveRepeatTemplate(RepeatTemplate t) =>
      _templates.put(t.id, jsonEncode(t.toJson()));

  Future<void> deleteRepeatTemplate(String id) => _templates.delete(id);

  Future<void> clearRepeatTemplates() => _templates.clear();

  // ── Daily suggestion state ────────────────────────────────────────────────────
  // Stored in meta box as 'suggestions_YYYY-MM-DD' → JSON map {templateId: decision}

  Map<String, String> getSuggestionState(String date) {
    final raw = _meta.get('suggestions_$date');
    if (raw == null) return {};
    return Map<String, String>.from(
        (jsonDecode(raw) as Map).cast<String, String>());
  }

  Future<void> saveSuggestionDecision(
      String date, String templateId, String decision) async {
    final state = getSuggestionState(date);
    state[templateId] = decision;
    await _meta.put('suggestions_$date', jsonEncode(state));
  }

  // ── Bulk ─────────────────────────────────────────────────────────────────────

  Future<void> clearAll() => Future.wait([
        _tasks.clear(),
        _routines.clear(),
        _streak.clear(),
        _settings.clear(),
        _logs.clear(),
        _meta.clear(),
        _recovery.clear(),
        _templates.clear(),
      ]);
}
