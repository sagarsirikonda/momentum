import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers/app_providers.dart';
import '../ai/ai_config.dart';
import 'voice_platform.dart';

/// Gemini's named voices offered in Settings, with Google's own one-word
/// description of each.
const geminiVoices = <(String name, String style)>[
  ('Zephyr', 'Bright'),
  ('Kore', 'Firm'),
  ('Puck', 'Upbeat'),
  ('Charon', 'Informative'),
  ('Aoede', 'Breezy'),
  ('Achernar', 'Soft'),
  ('Sulafat', 'Warm'),
  ('Vindemiatrix', 'Gentle'),
  ('Achird', 'Friendly'),
  ('Iapetus', 'Clear'),
];

class VoiceConfig {
  final bool loaded;
  final bool hasKey;
  final String? keyTail;
  final bool consented;

  /// Null: Gemini's own default voice.
  final String? voiceName;
  final bool speakReplies;
  final bool micOnToday;

  const VoiceConfig({
    this.loaded = false,
    this.hasKey = false,
    this.keyTail,
    this.consented = false,
    this.voiceName,
    this.speakReplies = true,
    this.micOnToday = true,
  });

  bool get isReady => hasKey && consented;
}

/// Voice settings. The key is the same one Your AI uses for Gemini and lives
/// only in Android's secure storage.
class VoiceConfigNotifier extends StateNotifier<VoiceConfig> {
  VoiceConfigNotifier(this._prefs, this._isPro) : super(const VoiceConfig()) {
    loading = refresh();
  }

  final SharedPreferences _prefs;
  final bool Function() _isPro;

  /// Done once the key has been looked up.
  late final Future<void> loading;

  static const _secure = FlutterSecureStorage();
  static final _keyName = AiConfigNotifier.keyName(AiProvider.gemini);
  static const _kConsented = 'voice_consented';
  static const _kVoice = 'voice_name';
  static const _kSpeak = 'voice_speak_replies';
  static const _kMic = 'voice_mic_on_today';

  /// Read by VoiceGate.kt, so the widget knows whether a tap can start.
  static const _widgetReadyKey = 'momentum_voice_ready';

  Future<String?> readKey() async {
    try {
      final k = (await _secure.read(key: _keyName))?.trim();
      return k == null || k.isEmpty ? null : k;
    } catch (_) {
      return null;
    }
  }

  Future<void> refresh() async {
    final key = await readKey();
    if (!mounted) return;
    state = VoiceConfig(
      loaded: true,
      hasKey: key != null,
      keyTail: key?.substring(key.length < 4 ? 0 : key.length - 4),
      consented: _prefs.getBool(_kConsented) ?? false,
      voiceName: _prefs.getString(_kVoice),
      speakReplies: _prefs.getBool(_kSpeak) ?? true,
      micOnToday: _prefs.getBool(_kMic) ?? true,
    );
    await _tellWidget();
  }

  Future<void> _tellWidget() async {
    if (!VoicePlatform.supported) return;
    try {
      await HomeWidget.saveWidgetData<bool>(
          _widgetReadyKey, state.isReady && _isPro());
      await VoicePlatform.instance.render();
    } catch (_) {
      // The widget keeps its last state.
    }
  }

  Future<void> saveKey(String key) async {
    await _secure.write(key: _keyName, value: key.trim());
    await refresh();
  }

  Future<void> removeKey() async {
    await _secure.delete(key: _keyName);
    await refresh();
  }

  Future<void> setConsented() async {
    await _prefs.setBool(_kConsented, true);
    await refresh();
  }

  Future<void> setVoice(String? name) async {
    name == null
        ? await _prefs.remove(_kVoice)
        : await _prefs.setString(_kVoice, name);
    await refresh();
  }

  Future<void> setSpeakReplies(bool v) async {
    await _prefs.setBool(_kSpeak, v);
    await refresh();
  }

  Future<void> setMicOnToday(bool v) async {
    await _prefs.setBool(_kMic, v);
    await refresh();
  }
}

final voiceConfigProvider =
    StateNotifierProvider<VoiceConfigNotifier, VoiceConfig>((ref) {
  // Not watched: a settings change must not reload this in mid-conversation.
  final n = VoiceConfigNotifier(ref.watch(sharedPreferencesProvider),
      () => ref.read(userSettingsProvider).isPro);
  ref.listen(
      userSettingsProvider.select((s) => s.isPro), (_, __) => n.refresh());
  return n;
});
