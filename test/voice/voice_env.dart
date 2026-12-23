import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:momentum/core/models/task_model.dart';
import 'package:momentum/core/providers/app_providers.dart';
import 'package:momentum/core/services/hive_service.dart';
import 'package:momentum/core/utils/momentum_day.dart';
import 'package:momentum/features/voice/gemini_live.dart';
import 'package:momentum/features/voice/voice_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's real data layer on a temporary folder, without Firebase.
class VoiceEnv {
  late ProviderContainer container;
  late SharedPreferences prefs;
  late Directory dir;

  /// What Dart asked Android to do, in order.
  final platform = <MethodCall>[];
  int streakActive = 0, streakRevoked = 0;

  static const channel = MethodChannel('momentum/voice');

  static Future<VoiceEnv> create({
    Uri? endpoint,
    Duration widgetSilence = const Duration(seconds: 10),
    Map<String, Object> prefs = const {},
    String? key = 'test-key-1234',
  }) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GeminiLive.forgetLimits();
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    HttpOverrides.global = null; // real sockets to the fake server
    final e = VoiceEnv();
    e.dir = await Directory.systemTemp.createTemp('momentum_voice_test');
    Hive.init(e.dir.path);
    await HiveService.instance.openBoxes();
    SharedPreferences.setMockInitialValues({
      'last_reset_ms': DateTime.now().millisecondsSinceEpoch,
      'voice_consented': true,
      ...prefs,
    });
    e.prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues(
        {if (key != null) 'ai_key_gemini': key});
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(channel, (c) async {
      e.platform.add(c);
      return switch (c.method) {
        'hello' || 'start' || 'hasMicrophone' || 'askMicrophone' => true,
        _ => null,
      };
    });
    m.setMockMethodCallHandler(
        const MethodChannel('home_widget'), (_) async => true);
    m.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (_) async => null);
    e.container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(e.prefs),
      currentUserProvider.overrideWith((ref) => Stream.value(null)),
      tasksProvider.overrideWith((ref) => TasksNotifier(
          onActive: () => e.streakActive++, onRevoke: () => e.streakRevoked++)),
      routinesProvider.overrideWith((ref) => RoutinesNotifier()),
      recoveryTasksProvider.overrideWith((ref) =>
          RecoveryTasksNotifier(onAllCompleted: () {}, onReopened: () {})),
      if (endpoint != null)
        voiceControllerProvider.overrideWith((ref) => VoiceController(
            ref.container,
            connect: () => GeminiLive(endpoint: endpoint),
            widgetSilence: widgetSilence,
            replyLimit: const Duration(milliseconds: 600))),
    ]);
    return e;
  }

  Future<void> dispose() async {
    container.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await Hive.close();
    await dir.delete(recursive: true);
  }

  List<TaskModel> get tasks => container.read(tasksProvider);
  TaskModel task(String title) => tasks.firstWhere((t) => t.title == title);
  bool has(String title) => tasks.any((t) => t.title == title);

  /// Also what's on disk: a change that isn't saved isn't a change.
  List<String> get saved =>
      HiveService.instance.getTasks().map((t) => t.title).toList();

  Future<TaskModel> add(String title,
      {DateTime? date,
      DateTime? at,
      TaskStatus status = TaskStatus.pending,
      TaskEffort effort = TaskEffort.low,
      int? carried,
      String? notes}) async {
    final t = TaskModel(
      id: 'id-${title.toLowerCase().replaceAll(' ', '-')}-${tasks.length}',
      title: title,
      notes: notes,
      effort: effort,
      status: status,
      addedToday: date == null && status != TaskStatus.carriedOver,
      createdAt: DateTime(2026, 12, 1, 9, tasks.length),
      scheduledDate: date,
      reminderAt: at,
      carriedDays: carried,
    );
    await container.read(tasksProvider.notifier).addTask(t);
    return t;
  }

  /// A button on the widget, exactly as Android delivers it.
  Future<void> tap(String name, [int? index]) =>
      fromAndroid('command', {'name': name, 'index': index});

  Future<void> fromAndroid(String method, [Object? args]) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
              channel.name,
              const StandardMethodCodec()
                  .encodeMethodCall(MethodCall(method, args)),
              (_) {});

  Map<Object?, Object?> get look =>
      platform.lastWhere((c) => c.method == 'state').arguments as Map;
  bool called(String method) => platform.any((c) => c.method == method);
}

DateTime day(int offset) {
  final t = momentumToday();
  return DateTime(t.year, t.month, t.day + offset);
}

String iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
