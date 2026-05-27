import '../models/daily_log_model.dart';
import '../models/routine_model.dart';
import '../models/streak_model.dart';
import '../models/task_model.dart';
import '../models/user_settings_model.dart';
import 'firestore_service.dart';
import 'hive_service.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  /// Pushes all local Hive data to Firestore.
  /// Performs a full replace: deletes all existing Firestore data then re-creates
  /// from Hive, ensuring cloud is an exact mirror of the local state.
  Future<void> push(String uid) async {
    final hive = HiveService.instance;
    final fs = FirestoreService.instance;

    await fs.deleteAllUserData(uid);

    await Future.wait([
      fs.batchSaveTasks(uid, hive.getTasks()),
      fs.batchSaveRoutines(uid, hive.getRoutines()),
      fs.batchSaveLogs(uid, hive.getAllLogs()),
    ]);

    final settings = hive.getSettings();
    if (settings != null) await fs.saveSettings(uid, settings);

    final streak = hive.getStreak();
    if (streak != null) await fs.saveStreak(uid, streak);

    await hive.setLastSyncAt(DateTime.now());
  }

  /// Pulls all Firestore data into Hive. Used on first install or reinstall
  /// when local Hive is empty.
  Future<void> pull(String uid) async {
    final hive = HiveService.instance;
    final fs = FirestoreService.instance;

    final results = await Future.wait([
      fs.allTasks(uid),
      fs.allRoutines(uid),
      fs.allLogs(uid),
      fs.getStreak(uid),
      fs.getSettings(uid),
    ]);

    final tasks = results[0] as List<TaskModel>;
    final routines = results[1] as List<RoutineModel>;
    final logs = results[2] as List<DailyLog>;
    final streak = results[3] as StreakData;
    final settings = results[4] as UserSettings;

    await hive.clearAll();

    await Future.wait([
      ...tasks.map(hive.saveTask),
      ...routines.map(hive.saveRoutine),
      ...logs.map(hive.saveLog),
    ]);
    await hive.saveStreak(streak);
    await hive.saveSettings(settings);
    await hive.setLastSyncAt(DateTime.now());
  }

  /// Silently pushes in the background if more than 12 hours have passed
  /// since the last sync. Fire-and-forget — caller does not await.
  void autoSyncIfNeeded(String uid) {
    final lastSync = HiveService.instance.getLastSyncAt();
    if (lastSync == null || DateTime.now().difference(lastSync).inHours >= 12) {
      push(uid).ignore();
    }
  }
}
