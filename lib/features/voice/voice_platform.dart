import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The line to Android (voice/VoiceBridge.kt): microphone, speaker, the
/// notification and the voice widgets.
class VoicePlatform {
  VoicePlatform._();
  static final VoicePlatform instance = VoicePlatform._();

  static const _channel = MethodChannel('momentum/voice');

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void Function()? onUiAttached;

  /// A button on a widget or the notification.
  void Function(String name, int? index)? onCommand;
  void Function(Uint8List pcm)? onMic;
  void Function(double level)? onLevel;
  void Function()? onDrained;
  void Function()? onAudioLost;

  /// Starts listening to Android. True when the app has a screen; false when
  /// a widget started Dart with the app closed.
  Future<bool> hello() async {
    if (!supported) return true;
    _channel.setMethodCallHandler(_handle);
    try {
      return await _channel.invokeMethod<bool>('hello') ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> _handle(MethodCall call) async {
    switch (call.method) {
      case 'uiAttached':
        onUiAttached?.call();
      case 'command':
        final m = call.arguments as Map;
        onCommand?.call(m['name'] as String, m['index'] as int?);
      case 'mic':
        onMic?.call(call.arguments as Uint8List);
      case 'level':
        onLevel?.call(call.arguments as double);
      case 'drained':
        onDrained?.call();
      case 'audioLost':
        onAudioLost?.call();
    }
  }

  Future<T?> _call<T>(String method, [Object? args]) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } catch (e) {
      debugPrint('Voice platform $method failed: $e');
      return null;
    }
  }

  /// Dart can take commands now; anything tapped before this is delivered.
  Future<void> ready() => _call('ready');
  Future<bool> hasMicrophone() async =>
      await _call<bool>('hasMicrophone') ?? false;
  Future<bool> askMicrophone() async =>
      await _call<bool>('askMicrophone') ?? false;
  Future<void> openAppSettings() => _call('openAppSettings');
  Future<bool> start() async => await _call<bool>('start') ?? false;
  Future<void> play(Uint8List pcm) => _call('play', pcm);
  Future<void> playEnd() => _call('playEnd');
  Future<void> flush() => _call('flush');
  Future<void> mute(bool on) => _call('mute', on);
  Future<void> show(Map<String, Object?> look) => _call('state', look);

  /// Plays 24 kHz speech without a conversation (voice picker); null stops it.
  Future<void> playClip(Uint8List? pcm) => _call('clip', pcm);
  Future<void> finish() => _call('finish');
  Future<void> render() => _call('render');
}
