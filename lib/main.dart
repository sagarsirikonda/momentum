import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app.dart';
import 'core/providers/app_providers.dart';
import 'core/services/hive_service.dart';
import 'core/services/home_widget_service.dart';
import 'core/services/notification_service.dart';
import 'features/voice/voice_controller.dart';
import 'features/voice/voice_platform.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A tap on the voice widget can start Dart with the app closed. Everything
  // below then runs as usual, but nothing is drawn until the app is opened.
  final voice = VoicePlatform.instance;
  final screen = Completer<void>();
  voice.onUiAttached = () {
    if (screen.isCompleted) {
      // Opened again while a voice session kept the app running.
      unawaited(_portraitOnly());
      _systemBars();
      HomeWidgetLinks.recheck();
    } else {
      screen.complete();
    }
  };
  final hasScreen = await voice.hello();
  if (hasScreen && !screen.isCompleted) screen.complete();

  // Init Hive before opening boxes
  await Hive.initFlutter();

  // Run orientation, Firebase init, notification init, and Hive boxes in parallel
  await Future.wait([
    // Without a screen Android never answers this call; it's made later then.
    if (hasScreen) _portraitOnly(),
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    NotificationService.instance.init(),
    HiveService.instance.openBoxes(),
  ]);

  // Forward all Flutter framework errors to Crashlytics
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  // Forward async errors that escape the widget tree
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // Firestore offline persistence disabled — Hive handles local storage
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );

  if (hasScreen) _systemBars();

  final prefs = await SharedPreferences.getInstance();

  // Remember a home screen widget tap that launched the app; the Today screen
  // acts on it once startup (sync, daily reset) has finished.
  await HomeWidgetLinks.init();

  final container = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
  ]);
  container.read(voiceControllerProvider);
  if (!screen.isCompleted) {
    // No screens to do this: keep the other widgets in step with changes made
    // by voice, and with tasks ticked on them meanwhile.
    container.listen(homeWidgetSyncProvider, (_, __) {});
    NotificationService.onPendingActions =
        () => applyPendingTaskActions(container.read);
  }
  unawaited(voice.ready());

  await screen.future;
  if (!hasScreen) {
    unawaited(_portraitOnly());
    _systemBars();
    await HomeWidgetLinks.recheck();
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const MomentumApp(),
    ),
  );
}

Future<void> _portraitOnly() => SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

void _systemBars() {
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0F1115),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
}
