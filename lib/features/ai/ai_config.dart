import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers/app_providers.dart';

/// The AI providers "Your AI" can talk to. Everything but Claude speaks the
/// OpenAI chat-completions format (Gemini through its OpenAI endpoint).
enum AiProvider { openai, anthropic, gemini, xai, groq, custom }

extension AiProviderInfo on AiProvider {
  String get label => switch (this) {
        AiProvider.openai => 'OpenAI',
        AiProvider.anthropic => 'Anthropic Claude',
        AiProvider.gemini => 'Google Gemini',
        AiProvider.xai => 'xAI',
        AiProvider.groq => 'GroqCloud',
        AiProvider.custom => 'Custom',
      };

  String get shortLabel => switch (this) {
        AiProvider.anthropic => 'Claude',
        AiProvider.gemini => 'Gemini',
        _ => label,
      };

  String get note => switch (this) {
        AiProvider.openai => 'GPT models',
        AiProvider.anthropic => 'Claude models',
        AiProvider.gemini => 'Free tier available',
        AiProvider.xai => 'Grok models',
        AiProvider.groq => 'Fast, free tier available',
        AiProvider.custom => 'Any OpenAI-compatible URL',
      };

  /// Where to get a key, shown on the key sheet.
  String get keyHint => switch (this) {
        AiProvider.openai => 'platform.openai.com › API keys',
        AiProvider.anthropic => 'platform.claude.com › API keys',
        AiProvider.gemini => 'aistudio.google.com › Get API key',
        AiProvider.xai => 'console.x.ai › API keys',
        AiProvider.groq => 'console.groq.com › API keys',
        AiProvider.custom => 'From your provider',
      };

  String get defaultBaseUrl => switch (this) {
        AiProvider.openai => 'https://api.openai.com/v1',
        AiProvider.anthropic => 'https://api.anthropic.com/v1',
        AiProvider.gemini =>
          'https://generativelanguage.googleapis.com/v1beta/openai',
        AiProvider.xai => 'https://api.x.ai/v1',
        AiProvider.groq => 'https://api.groq.com/openai/v1',
        AiProvider.custom => '',
      };

  /// A starting model. The Model screen lists the provider's live models,
  /// so a stale default is easy to change.
  String get defaultModel => switch (this) {
        AiProvider.openai => 'gpt-4.1-mini',
        AiProvider.anthropic => 'claude-opus-5-5',
        AiProvider.gemini => 'gemini-2.5-flash',
        AiProvider.xai => 'grok-3-mini',
        AiProvider.groq => 'llama-3.3-70b-versatile',
        AiProvider.custom => '',
      };

  bool get isAnthropic => this == AiProvider.anthropic;
}

/// Non-secret settings (SharedPreferences). The key itself lives only in
/// secure storage (Android Keystore) and is never synced, logged or exported.
class AiConfig {
  final AiProvider provider;
  final String model;
  final String customBaseUrl;
  final bool hasKey;
  final String? keyTail; // last 3 characters, for "••••x91"
  final bool consented;
  final List<String> recentQuestions;
  final bool loaded;

  const AiConfig({
    this.provider = AiProvider.groq,
    this.model = '',
    this.customBaseUrl = '',
    this.hasKey = false,
    this.keyTail,
    this.consented = false,
    this.recentQuestions = const [],
    this.loaded = false,
  });

  String get baseUrl {
    final raw = provider == AiProvider.custom
        ? customBaseUrl
        : provider.defaultBaseUrl;
    return raw.trim().replaceAll(RegExp(r'/+$'), '');
  }

  String get effectiveModel =>
      model.trim().isNotEmpty ? model.trim() : provider.defaultModel;

  /// Ready to ask: a key, a model, and (for Custom) an HTTPS URL.
  bool get isReady =>
      hasKey &&
      effectiveModel.isNotEmpty &&
      (provider != AiProvider.custom || isValidBaseUrl(customBaseUrl));

  static bool isValidBaseUrl(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null || !u.hasScheme || u.host.isEmpty) return false;
    return u.scheme == 'https';
  }

  AiConfig copyWith({
    AiProvider? provider,
    String? model,
    String? customBaseUrl,
    bool? hasKey,
    String? keyTail,
    bool clearKeyTail = false,
    bool? consented,
    List<String>? recentQuestions,
    bool? loaded,
  }) =>
      AiConfig(
        provider: provider ?? this.provider,
        model: model ?? this.model,
        customBaseUrl: customBaseUrl ?? this.customBaseUrl,
        hasKey: hasKey ?? this.hasKey,
        keyTail: clearKeyTail ? null : (keyTail ?? this.keyTail),
        consented: consented ?? this.consented,
        recentQuestions: recentQuestions ?? this.recentQuestions,
        loaded: loaded ?? this.loaded,
      );
}

class AiConfigNotifier extends StateNotifier<AiConfig> {
  final SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  static const _kProvider = 'ai_provider';
  static const _kModelPrefix = 'ai_model_'; // per provider
  static const _kBaseUrl = 'ai_custom_base_url';
  static const _kConsented = 'ai_consented';
  static const _kRecent = 'ai_recent_questions';
  static String keyName(AiProvider p) => 'ai_key_${p.name}';

  AiConfigNotifier(this._prefs) : super(const AiConfig()) {
    _load();
  }

  Future<void> _load() async {
    final provider = AiProvider.values.firstWhere(
      (p) => p.name == _prefs.getString(_kProvider),
      orElse: () => AiProvider.groq,
    );
    state = AiConfig(
      provider: provider,
      model: _prefs.getString('$_kModelPrefix${provider.name}') ?? '',
      customBaseUrl: _prefs.getString(_kBaseUrl) ?? '',
      consented: _prefs.getBool(_kConsented) ?? false,
      recentQuestions: _prefs.getStringList(_kRecent) ?? const [],
    );
    await refreshKey();
    state = state.copyWith(loaded: true);
  }

  /// Looks the key up again (Voice can change the Gemini key too).
  Future<void> refreshKey() async {
    String? key;
    try {
      key = await _secure.read(key: keyName(state.provider));
    } catch (_) {
      key = null; // keystore unavailable: treat as no key
    }
    final has = key != null && key.isNotEmpty;
    state = state.copyWith(
      hasKey: has,
      keyTail: has ? key.substring(key.length - (key.length < 3 ? key.length : 3)) : null,
      clearKeyTail: !has,
    );
  }

  /// Read the key for the current provider. Only the AI client calls this,
  /// right before a request; it is never kept in app state.
  Future<String?> readKey() async {
    try {
      return await _secure.read(key: keyName(state.provider));
    } catch (_) {
      return null;
    }
  }

  Future<void> setProvider(AiProvider p) async {
    await _prefs.setString(_kProvider, p.name);
    state = state.copyWith(
      provider: p,
      model: _prefs.getString('$_kModelPrefix${p.name}') ?? '',
    );
    await refreshKey();
  }

  Future<void> setModel(String model) async {
    await _prefs.setString(
        '$_kModelPrefix${state.provider.name}', model.trim());
    state = state.copyWith(model: model.trim());
  }

  Future<void> setCustomBaseUrl(String url) async {
    await _prefs.setString(_kBaseUrl, url.trim());
    state = state.copyWith(customBaseUrl: url.trim());
  }

  Future<void> saveKey(String key) async {
    await _secure.write(key: keyName(state.provider), value: key.trim());
    await refreshKey();
  }

  Future<void> removeKey() async {
    await _secure.delete(key: keyName(state.provider));
    await refreshKey();
  }

  Future<void> setConsented(bool v) async {
    await _prefs.setBool(_kConsented, v);
    state = state.copyWith(consented: v);
  }

  /// Questions only (never answers), newest first, at most 5.
  Future<void> rememberQuestion(String q) async {
    final list = [
      q,
      ...state.recentQuestions.where((x) => x.toLowerCase() != q.toLowerCase()),
    ].take(5).toList();
    await _prefs.setStringList(_kRecent, list);
    state = state.copyWith(recentQuestions: list);
  }

  Future<void> clearRecent() async {
    await _prefs.remove(_kRecent);
    state = state.copyWith(recentQuestions: const []);
  }
}

final aiConfigProvider =
    StateNotifierProvider<AiConfigNotifier, AiConfig>((ref) {
  return AiConfigNotifier(ref.watch(sharedPreferencesProvider));
});
