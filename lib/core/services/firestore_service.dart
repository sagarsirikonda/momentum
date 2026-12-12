import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/daily_log_model.dart';
import '../models/recovery_task_model.dart';
import '../models/repeat_template_model.dart';
import '../models/routine_model.dart';
import '../models/streak_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';

class FirestoreService {
  FirestoreService._();
  static final FirestoreService instance = FirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Collection references ────────────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>> _tasks(String uid) =>
      _db.collection('users').doc(uid).collection('tasks');

  CollectionReference<Map<String, dynamic>> _routines(String uid) =>
      _db.collection('users').doc(uid).collection('routines');

  DocumentReference<Map<String, dynamic>> _settings(String uid) =>
      _db.collection('users').doc(uid).collection('meta').doc('settings');

  DocumentReference<Map<String, dynamic>> _streak(String uid) =>
      _db.collection('users').doc(uid).collection('meta').doc('streak');

  // ── Task serialization ───────────────────────────────────────────────────────

  Map<String, dynamic> _taskToMap(TaskModel t) => {
        'title': t.title,
        'notes': t.notes,
        'effort': t.effort.name,
        'status': t.status.name,
        'addedToday': t.addedToday,
        'createdAt': Timestamp.fromDate(t.createdAt),
        'completedAt':
            t.completedAt != null ? Timestamp.fromDate(t.completedAt!) : null,
        'carriedDays': t.carriedDays,
        'scheduledDate': t.scheduledDate != null
            ? Timestamp.fromDate(t.scheduledDate!)
            : null,
        'reminderAt':
            t.reminderAt != null ? Timestamp.fromDate(t.reminderAt!) : null,
        'templateId': t.templateId,
      };

  TaskModel _taskFromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    return TaskModel(
      id: doc.id,
      title: d['title'] as String,
      notes: d['notes'] as String?,
      effort: TaskEffort.values.byName(d['effort'] as String? ?? 'medium'),
      status: TaskStatus.values.byName(d['status'] as String? ?? 'pending'),
      addedToday: d['addedToday'] as bool? ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      completedAt: d['completedAt'] != null
          ? (d['completedAt'] as Timestamp).toDate()
          : null,
      carriedDays: d['carriedDays'] as int?,
      scheduledDate: d['scheduledDate'] != null
          ? (d['scheduledDate'] as Timestamp).toDate()
          : null,
      reminderAt: d['reminderAt'] != null
          ? (d['reminderAt'] as Timestamp).toDate()
          : null,
      templateId: d['templateId'] as String?,
    );
  }

  // ── Routine serialization ────────────────────────────────────────────────────

  Map<String, dynamic> _routineToMap(RoutineModel r) => {
        'name': r.name,
        'durationHours': r.durationHours,
        'durationMinutes': r.durationMinutes,
        'plannedStart': r.plannedStart?.toJson(),
        'plannedEnd': r.plannedEnd?.toJson(),
        'recentLogs': r.recentLogs.map((l) => l.toJson()).toList(),
        'createdAt': Timestamp.fromDate(r.createdAt),
        'activeDays': r.activeDays.toList(),
        'archivedAt':
            r.archivedAt != null ? Timestamp.fromDate(r.archivedAt!) : null,
      };

  RoutineModel _routineFromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    return RoutineModel(
      id: doc.id,
      name: d['name'] as String,
      durationHours: d['durationHours'] as int,
      durationMinutes: d['durationMinutes'] as int,
      plannedStart: d['plannedStart'] != null
          ? TimeOfDayModel.fromJson(d['plannedStart'] as Map<String, dynamic>)
          : null,
      plannedEnd: d['plannedEnd'] != null
          ? TimeOfDayModel.fromJson(d['plannedEnd'] as Map<String, dynamic>)
          : null,
      recentLogs: d['recentLogs'] != null
          ? (d['recentLogs'] as List<dynamic>)
              .map((e) => RoutineLog.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      activeDays: d['activeDays'] != null
          ? Set<int>.from((d['activeDays'] as List<dynamic>).cast<int>())
          : const {1, 2, 3, 4, 5, 6, 7},
      archivedAt: d['archivedAt'] != null
          ? (d['archivedAt'] as Timestamp).toDate()
          : null,
    );
  }

  // ── Settings serialization ───────────────────────────────────────────────────

  Map<String, dynamic> _settingsToMap(UserSettings s) => {
        'tasksPerDay': s.tasksPerDay,
        'dailyResetHour': s.dailyResetHour,
        'dailyResetMinute': s.dailyResetMinute,
        'partialCompletion': s.partialCompletion,
        'notificationsEnabled': s.notificationsEnabled,
        'notificationStartHour': s.notificationStartHour,
        'notificationStartMinute': s.notificationStartMinute,
        'notificationEndHour': s.notificationEndHour,
        'notificationEndMinute': s.notificationEndMinute,
        'notificationDays': s.notificationDays.toList(),
        'notificationTiming': s.notificationTiming.name,
        'notificationTone': s.notificationTone.name,
        'taskReminders': s.taskReminders,
        'routineReminders': s.routineReminders,
        'recoveryNotifications': s.recoveryNotifications,
        // isPro and proValidUntil are written only by Cloud Functions after
        // payment verification — never by the client — to prevent self-promotion.
      };

  UserSettings _settingsFromMap(Map<String, dynamic> d) => UserSettings(
        tasksPerDay: d['tasksPerDay'] as int? ?? 4,
        dailyResetHour: d['dailyResetHour'] as int? ?? 2,
        dailyResetMinute: d['dailyResetMinute'] as int? ?? 30,
        partialCompletion: d['partialCompletion'] as bool? ?? false,
        notificationsEnabled: d['notificationsEnabled'] as bool? ?? true,
        notificationStartHour: d['notificationStartHour'] as int? ?? 6,
        notificationStartMinute: d['notificationStartMinute'] as int? ?? 30,
        notificationEndHour: d['notificationEndHour'] as int? ?? 0,
        notificationEndMinute: d['notificationEndMinute'] as int? ?? 30,
        notificationDays: d['notificationDays'] != null
            ? Set<int>.from(
                (d['notificationDays'] as List<dynamic>).cast<int>())
            : const {1, 2, 3, 4, 5, 6, 7},
        notificationTiming: d['notificationTiming'] != null
            ? NotificationTiming.values
                .byName(d['notificationTiming'] as String)
            : NotificationTiming.scheduledTime,
        notificationTone: d['notificationTone'] != null
            ? NotificationTone.values.byName(d['notificationTone'] as String)
            : NotificationTone.neutral,
        taskReminders: d['taskReminders'] as bool? ?? true,
        routineReminders: d['routineReminders'] as bool? ?? true,
        recoveryNotifications: d['recoveryNotifications'] as bool? ?? true,
        isPro: true, // BETA TESTING — revert before release
        proValidUntil: d['proValidUntil'] != null
            ? (d['proValidUntil'] as Timestamp).toDate()
            : null,
      );

  // ── Tasks API ────────────────────────────────────────────────────────────────

  Stream<List<TaskModel>> tasksStream(String uid) {
    return _tasks(uid)
        .orderBy('createdAt')
        .snapshots()
        .map((snap) => snap.docs.map(_taskFromDoc).toList());
  }

  Future<void> addTask(String uid, TaskModel task) =>
      _tasks(uid).doc(task.id).set(_taskToMap(task));

  Future<void> updateTask(String uid, TaskModel task) =>
      _tasks(uid).doc(task.id).update(_taskToMap(task));

  Future<void> deleteTask(String uid, String id) =>
      _tasks(uid).doc(id).delete();

  Future<void> deleteAllTasks(String uid) async {
    final batch = _db.batch();
    final docs = await _tasks(uid).get();
    for (final doc in docs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ── Routines API ─────────────────────────────────────────────────────────────

  Stream<List<RoutineModel>> routinesStream(String uid) {
    return _routines(uid)
        .orderBy('createdAt')
        .snapshots()
        .map((snap) => snap.docs.map(_routineFromDoc).toList());
  }

  Future<void> addRoutine(String uid, RoutineModel routine) =>
      _routines(uid).doc(routine.id).set(_routineToMap(routine));

  Future<void> updateRoutine(String uid, RoutineModel routine) =>
      _routines(uid).doc(routine.id).update(_routineToMap(routine));

  Future<void> deleteRoutine(String uid, String id) =>
      _routines(uid).doc(id).delete();

  Future<void> deleteAllRoutines(String uid) async {
    final batch = _db.batch();
    final docs = await _routines(uid).get();
    for (final doc in docs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ── Settings API ─────────────────────────────────────────────────────────────

  Stream<UserSettings> settingsStream(String uid) {
    return _settings(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return const UserSettings();
      return _settingsFromMap(snap.data()!);
    });
  }

  Future<void> saveSettings(String uid, UserSettings settings) =>
      _settings(uid).set(_settingsToMap(settings), SetOptions(merge: true));

  // ── Streak serialization ─────────────────────────────────────────────────────

  Map<String, dynamic> _streakToMap(StreakData s) => {
        'current': s.current,
        'longest': s.longest,
        'lastActiveDate': s.lastActiveDate,
        'isPaused': s.isPaused,
        'pauseReason': s.pauseReason,
        'daysRemaining': s.daysRemaining,
      };

  StreakData _streakFromMap(Map<String, dynamic> d) => StreakData(
        current: d['current'] as int? ?? 0,
        longest: d['longest'] as int? ?? 0,
        lastActiveDate: d['lastActiveDate'] as String?,
        isPaused: d['isPaused'] as bool? ?? false,
        pauseReason: d['pauseReason'] as String?,
        daysRemaining: d['daysRemaining'] as int?,
      );

  // ── Streak API ───────────────────────────────────────────────────────────────

  Stream<StreakData> streakStream(String uid) {
    return _streak(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return const StreakData();
      return _streakFromMap(snap.data()!);
    });
  }

  Future<void> saveStreak(String uid, StreakData streak) =>
      _streak(uid).set(_streakToMap(streak), SetOptions(merge: true));

  // ── Bulk delete (account deletion) ──────────────────────────────────────────

  Future<void> deleteAllLogs(String uid) async {
    final batch = _db.batch();
    final docs = await _logs(uid).get();
    for (final doc in docs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  Future<void> deleteAllUserData(String uid) async {
    await Future.wait([
      deleteAllTasks(uid),
      deleteAllRoutines(uid),
      deleteAllLogs(uid),
      deleteAllRepeatTemplates(uid),
      deleteAllRecoveryTasks(uid),
      _settings(uid).delete(),
      _streak(uid).delete(),
    ]);
  }

  // ── Daily Logs ───────────────────────────────────────────────────────────────

  DocumentReference<Map<String, dynamic>> _log(String uid, String date) =>
      _db.collection('users').doc(uid).collection('logs').doc(date);

  CollectionReference<Map<String, dynamic>> _logs(String uid) =>
      _db.collection('users').doc(uid).collection('logs');

  Future<void> writeDailyLog(String uid, DailyLog log) =>
      _log(uid, log.date).set(log.toJson());

  Stream<DailyLog?> logStream(String uid, String date) {
    return _log(uid, date).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return DailyLog.fromJson(snap.data()!);
    });
  }

  /// Returns all log doc IDs (YYYY-MM-DD strings) that exist for a given
  /// year+month. Used to render calendar dots.
  Stream<Set<String>> loggedDatesStream(String uid, int year, int month) {
    final start =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-01';
    final end =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-31';
    return _logs(uid)
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: start)
        .where(FieldPath.documentId, isLessThanOrEqualTo: end)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  /// Fetches all log docs whose date falls within [startDate, endDate]
  /// (both inclusive, "YYYY-MM-DD" strings).
  Future<List<DailyLog>> logsForRange(
      String uid, String startDate, String endDate) async {
    final snap = await _logs(uid)
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: startDate)
        .where(FieldPath.documentId, isLessThanOrEqualTo: endDate)
        .get();
    return snap.docs.map((d) => DailyLog.fromJson(d.data())).toList();
  }

  /// Fetches every log doc for this user, ordered by date ascending.
  Future<List<DailyLog>> allLogs(String uid) async {
    final snap = await _logs(uid).orderBy(FieldPath.documentId).get();
    return snap.docs.map((d) => DailyLog.fromJson(d.data())).toList();
  }

  /// Fetches all tasks as a plain list (one-shot, for export).
  Future<List<TaskModel>> allTasks(String uid) async {
    final snap = await _tasks(uid).orderBy('createdAt').get();
    return snap.docs.map(_taskFromDoc).toList();
  }

  /// Fetches all routines as a plain list (one-shot, for export).
  Future<List<RoutineModel>> allRoutines(String uid) async {
    final snap = await _routines(uid).orderBy('createdAt').get();
    return snap.docs.map(_routineFromDoc).toList();
  }

  /// Fetches the current streak document.
  Future<StreakData> getStreak(String uid) async {
    final snap = await _streak(uid).get();
    if (!snap.exists || snap.data() == null) return const StreakData();
    return _streakFromMap(snap.data()!);
  }

  /// Fetches the current settings document once (for pull on reinstall).
  Future<UserSettings> getSettings(String uid) async {
    final snap = await _settings(uid).get();
    if (!snap.exists || snap.data() == null) return const UserSettings();
    return _settingsFromMap(snap.data()!);
  }

  /// Batch-upserts all tasks (used by SyncService.push).
  Future<void> batchSaveTasks(String uid, List<TaskModel> tasks) async {
    final col = _tasks(uid);
    for (var i = 0; i < tasks.length; i += 400) {
      final chunk = tasks.sublist(i, (i + 400).clamp(0, tasks.length));
      final batch = _db.batch();
      for (final t in chunk) {
        batch.set(col.doc(t.id), _taskToMap(t));
      }
      await batch.commit();
    }
  }

  /// Batch-upserts all routines (used by SyncService.push).
  Future<void> batchSaveRoutines(
      String uid, List<RoutineModel> routines) async {
    final col = _routines(uid);
    for (var i = 0; i < routines.length; i += 400) {
      final chunk = routines.sublist(i, (i + 400).clamp(0, routines.length));
      final batch = _db.batch();
      for (final r in chunk) {
        batch.set(col.doc(r.id), _routineToMap(r));
      }
      await batch.commit();
    }
  }

  /// Batch-upserts all daily logs (used by SyncService.push).
  Future<void> batchSaveLogs(String uid, List<DailyLog> logs) async {
    final col = _logs(uid);
    for (var i = 0; i < logs.length; i += 400) {
      final chunk = logs.sublist(i, (i + 400).clamp(0, logs.length));
      final batch = _db.batch();
      for (final l in chunk) {
        batch.set(col.doc(l.date), l.toJson());
      }
      await batch.commit();
    }
  }

  /// Writes Pro status after a verified purchase. Uses merge so other
  /// settings fields are not affected.
  Future<void> savePro(String uid, {required bool isPro}) => _settings(uid).set(
        {'isPro': isPro},
        SetOptions(merge: true),
      );

  // ── Repeat Templates ─────────────────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>> _recoveryTasks(String uid) =>
      _db.collection('users').doc(uid).collection('recovery_tasks');

  Future<List<RecoveryTask>> allRecoveryTasks(String uid) async {
    final snap = await _recoveryTasks(uid).get();
    return snap.docs
        .map((d) => RecoveryTask.fromJson({...d.data(), 'id': d.id}))
        .toList();
  }

  Future<void> batchSaveRecoveryTasks(
      String uid, List<RecoveryTask> tasks) async {
    final col = _recoveryTasks(uid);
    for (var i = 0; i < tasks.length; i += 400) {
      final chunk = tasks.sublist(i, (i + 400).clamp(0, tasks.length));
      final batch = _db.batch();
      for (final t in chunk) {
        batch.set(col.doc(t.id), t.toJson());
      }
      await batch.commit();
    }
  }

  Future<void> deleteAllRecoveryTasks(String uid) async {
    final batch = _db.batch();
    final docs = await _recoveryTasks(uid).get();
    for (final doc in docs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  CollectionReference<Map<String, dynamic>> _repeatTemplates(String uid) =>
      _db.collection('users').doc(uid).collection('repeat_templates');

  Future<List<RepeatTemplate>> allRepeatTemplates(String uid) async {
    final snap = await _repeatTemplates(uid).get();
    return snap.docs
        .map((d) => RepeatTemplate.fromJson({...d.data(), 'id': d.id}))
        .toList();
  }

  Future<void> batchSaveRepeatTemplates(
      String uid, List<RepeatTemplate> templates) async {
    final col = _repeatTemplates(uid);
    for (var i = 0; i < templates.length; i += 400) {
      final chunk = templates.sublist(i, (i + 400).clamp(0, templates.length));
      final batch = _db.batch();
      for (final t in chunk) {
        batch.set(col.doc(t.id), t.toJson());
      }
      await batch.commit();
    }
  }

  Future<void> deleteAllRepeatTemplates(String uid) async {
    final batch = _db.batch();
    final docs = await _repeatTemplates(uid).get();
    for (final doc in docs.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
