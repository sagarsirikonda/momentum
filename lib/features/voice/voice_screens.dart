import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_components.dart';
import '../ai/ai_config.dart';
import '../ai/your_ai_screens.dart';
import 'gemini_live.dart';
import 'voice_config.dart';
import 'voice_platform.dart';
import 'voice_tools.dart';

Future<void> _saveKey(WidgetRef ref, String key) async {
  await ref.read(voiceConfigProvider.notifier).saveKey(key);
  await ref.read(aiConfigProvider.notifier).refreshKey();
}

class _KeyField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  const _KeyField({required this.controller, this.onChanged});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        onChanged: onChanged,
        decoration: const InputDecoration(hintText: 'Paste your key'),
      );
}

// ── First time: the key ─────────────────────────────────────────────────────

class VoiceSetupScreen extends ConsumerStatefulWidget {
  const VoiceSetupScreen({super.key});

  @override
  ConsumerState<VoiceSetupScreen> createState() => _VoiceSetupScreenState();
}

class _VoiceSetupScreenState extends ConsumerState<VoiceSetupScreen> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  const AiHeader(title: 'Voice'),
                  const SizedBox(height: 28),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                          color: AppColors.accentWash, shape: BoxShape.circle),
                      child: const Icon(Icons.mic_none_rounded,
                          size: 30, color: AppColors.accentText),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('Talk to your day', style: AppTextStyles.headingLarge),
                  const SizedBox(height: 8),
                  Text(
                    'Add, change and tick off tasks by voice, or ask about your history. Voice runs on Gemini Live with your own key.',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  Text('Gemini API key', style: AppTextStyles.labelLarge),
                  const SizedBox(height: 8),
                  _KeyField(
                      controller: _key, onChanged: (_) => setState(() {})),
                  const SizedBox(height: 10),
                  Text(
                    'Get one at ${AiProvider.gemini.keyHint}. Stored only on this phone. If Your AI already uses Gemini, the same key is used.',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textMuted, height: 1.45),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(children: [
                AppButton(
                  label: 'Save and continue',
                  fullWidth: true,
                  onPressed: _key.text.trim().isEmpty
                      ? null
                      : () async {
                          await _saveKey(ref, _key.text);
                          if (context.mounted) context.pop(true);
                        },
                ),
                const SizedBox(height: 6),
                AppButton.ghost(
                    label: 'Not now',
                    fullWidth: true,
                    onPressed: () => context.pop(false)),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ── First time: what gets sent (also from Settings) ─────────────────────────

class VoiceConsentScreen extends ConsumerWidget {
  final bool viewOnly;
  const VoiceConsentScreen({super.key, this.viewOnly = false});

  static const _points = [
    (
      'Your voice goes to Google',
      'While voice is listening, your speech goes straight from this phone to Gemini. Task and routine names and results are sent too. Notes never are.'
    ),
    (
      'Free keys share more with Google',
      'On Gemini’s free tier, Google uses this content to improve its products. On a paid key it does not.'
    ),
    (
      'It can change your tasks',
      'Voice can add, edit, complete and delete tasks. Deleting always asks first. Everything else has Undo.'
    ),
    (
      'It only listens when you ask',
      'The microphone turns on when you tap it, and off when you close voice or stop talking for a while. Android shows a dot while it’s on.'
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  AiHeader(
                      title: viewOnly ? 'What gets sent' : 'Before you start'),
                  const SizedBox(height: 16),
                  for (final (title, text) in _points)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: const BoxDecoration(
                          border: Border(
                              bottom:
                                  BorderSide(color: AppColors.borderSubtle))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: AppTextStyles.bodyLarge
                                  .copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(text,
                              style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary, height: 1.5)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (!viewOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Column(children: [
                  AppButton(
                    label: 'I understand',
                    fullWidth: true,
                    onPressed: () async {
                      await ref
                          .read(voiceConfigProvider.notifier)
                          .setConsented();
                      if (context.mounted) context.pop(true);
                    },
                  ),
                  const SizedBox(height: 6),
                  AppButton.ghost(
                      label: 'Not now',
                      fullWidth: true,
                      onPressed: () => context.pop(false)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Settings › Voice ────────────────────────────────────────────────────────

class VoiceSettingsScreen extends ConsumerStatefulWidget {
  const VoiceSettingsScreen({super.key});

  @override
  ConsumerState<VoiceSettingsScreen> createState() =>
      _VoiceSettingsScreenState();
}

class _VoiceSettingsScreenState extends ConsumerState<VoiceSettingsScreen> {
  String? _test;
  Color? _testColor;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(voiceConfigProvider.notifier).refresh());
  }

  /// Opens a real Live session with the real tools, then closes it.
  Future<void> _runTest() async {
    final key = await ref.read(voiceConfigProvider.notifier).readKey();
    if (!mounted) return;
    if (key == null) {
      setState(() {
        _test = 'Add your Gemini key first';
        _testColor = AppColors.warning;
      });
      return;
    }
    setState(() {
      _testing = true;
      _test = 'Checking…';
      _testColor = AppColors.textSecondary;
    });
    String text;
    Color color;
    try {
      final model = await _tryModels(key);
      text = 'Works with $model';
      color = AppColors.success;
    } on VoiceException catch (e) {
      text = e.message;
      color = AppColors.error;
    }
    if (!mounted) return;
    setState(() {
      _testing = false;
      _test = text;
      _testColor = color;
    });
  }

  static Future<String> _tryModels(String key) async {
    VoiceException? last;
    for (final m in GeminiLive.available) {
      final live = GeminiLive();
      try {
        await live.connect(
            key: key,
            setup: GeminiLive.buildSetup(
                model: m, instructions: 'Test.', tools: allVoiceTools));
        return m;
      } on VoiceException catch (e) {
        last = e;
        if (e.kind == VoiceErrorKind.limit) GeminiLive.rest(m);
        if (e.kind != VoiceErrorKind.noModel &&
            e.kind != VoiceErrorKind.limit) {
          rethrow;
        }
      } finally {
        unawaited(live.close());
      }
    }
    throw last!;
  }

  Future<void> _editKey() async {
    final c = TextEditingController();
    final key = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadii.sheet))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Gemini API key', style: AppTextStyles.headingMedium),
            const SizedBox(height: 6),
            Text(
                'Get one at ${AiProvider.gemini.keyHint}. Your AI uses the same Gemini key.',
                style: AppTextStyles.bodySmall),
            const SizedBox(height: 16),
            _KeyField(controller: c),
            const SizedBox(height: 18),
            AppButton(
                label: 'Save key',
                fullWidth: true,
                onPressed: () => Navigator.pop(ctx, c.text.trim())),
          ],
        ),
      ),
    );
    if (key == null || key.isEmpty) return;
    await _saveKey(ref, key);
    if (mounted) setState(() => _test = null);
  }

  Future<void> _removeKey() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Remove key?', style: AppTextStyles.headingSmall),
        content: Text(
          'The Gemini key is deleted from this phone and voice turns off. Your AI can\'t use Gemini without it either.',
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(voiceConfigProvider.notifier).removeKey();
    await ref.read(aiConfigProvider.notifier).refreshKey();
    if (mounted) setState(() => _test = null);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ref.watch(voiceConfigProvider);
    final config = ref.read(voiceConfigProvider.notifier);
    final isPro = ref.watch(userSettingsProvider).isPro;
    Widget toggle(bool value, Future<void> Function(bool) set) => Switch(
          value: value,
          onChanged: set,
        );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const AiHeader(
                title: 'Voice', trailing: AppTag('PRO', tone: TagTone.violet)),
            if (!isPro) ...[
              const SizedBox(height: 20),
              Text(
                'Voice is part of Pro. Add, change and tick off tasks by talking.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 14),
              AppButton(
                  label: 'Get Pro',
                  fullWidth: true,
                  onPressed: () => context.push('/settings/subscription')),
            ] else ...[
              const AiLabel('Connection'),
              GroupCard(children: [
                AiTile(
                  title: 'Gemini API key',
                  subtitle: !cfg.loaded
                      ? '…'
                      : cfg.hasKey
                          ? 'Ends in ${cfg.keyTail}'
                          : 'Not set',
                  subtitleColor:
                      cfg.loaded && !cfg.hasKey ? AppColors.warning : null,
                  chevron: true,
                  onTap: _editKey,
                ),
                AiTile(
                  title: 'Test connection',
                  subtitle: _test ?? 'Checks that Live works with your key',
                  subtitleColor: _testColor,
                  chevron: !_testing,
                  onTap: _testing ? null : _runTest,
                  trailing: _testing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.accent))
                      : null,
                ),
              ]),
              const AiLabel('Conversation'),
              GroupCard(children: [
                AiTile(
                  title: 'Voice',
                  subtitle: cfg.voiceName ?? 'Hear and pick how it sounds',
                  chevron: true,
                  onTap: () => context.push('/settings/voice/sound'),
                ),
                AiTile(
                  title: 'Speak replies',
                  subtitle: 'Off shows replies as text only',
                  onTap: () => config.setSpeakReplies(!cfg.speakReplies),
                  trailing: toggle(cfg.speakReplies, config.setSpeakReplies),
                ),
                AiTile(
                  title: 'Mic button on Today',
                  subtitle: 'The widget works either way',
                  onTap: () => config.setMicOnToday(!cfg.micOnToday),
                  trailing: toggle(cfg.micOnToday, config.setMicOnToday),
                ),
              ]),
              const AiLabel('Privacy'),
              GroupCard(children: [
                AiTile(
                  title: 'What gets sent',
                  subtitle: 'Voice, names and results, never notes',
                  chevron: true,
                  onTap: () => context.push('/voice/consent?view=1'),
                ),
                if (cfg.hasKey)
                  AiTile(
                    title: 'Remove key',
                    subtitle: 'Turns voice off on this phone',
                    chevron: true,
                    onTap: _removeKey,
                  ),
              ]),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Conversations aren’t saved in Momentum. Your Gemini plan sets the limits and any cost.',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textMuted, height: 1.5),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── How it sounds ───────────────────────────────────────────────────────────

class VoiceSoundScreen extends ConsumerStatefulWidget {
  const VoiceSoundScreen({super.key});

  @override
  ConsumerState<VoiceSoundScreen> createState() => _VoiceSoundScreenState();
}

class _VoiceSoundScreenState extends ConsumerState<VoiceSoundScreen> {
  String? _loading;
  GeminiLive? _live;

  /// Heard before: playing it again costs nothing.
  static final _clips = <String, Uint8List>{};

  @override
  void dispose() {
    _live?.close();
    VoicePlatform.instance.playClip(null);
    super.dispose();
  }

  Future<void> _hear(String name) async {
    if (_loading != null) return;
    if (_clips[name] case final clip?) {
      await VoicePlatform.instance.playClip(clip);
      return;
    }
    final key = await ref.read(voiceConfigProvider.notifier).readKey();
    if (!mounted) return;
    if (key == null) {
      _say('Add your Gemini key first');
      return;
    }
    setState(() => _loading = name);
    final live = _live = GeminiLive();
    try {
      await live.connect(
        key: key,
        setup: GeminiLive.buildSetup(
          model: GeminiLive.available.first,
          instructions:
              'Read out exactly the sentence you are given, warmly, and nothing else.',
          tools: const [],
          voiceName: name,
        ),
      );
      live.sendText('Done. Bus tickets is at seven now.');
      final pcm = BytesBuilder(copy: false);
      await for (final e in live.events.timeout(const Duration(seconds: 12))) {
        if (e is LiveAudio) pcm.add(e.pcm);
        if (e is LiveTurnComplete && pcm.isNotEmpty) break;
        if (e is LiveClosed) {
          throw e.error ??
              const VoiceException(VoiceErrorKind.other, 'No sound came back.');
        }
      }
      final clip = _clips[name] = pcm.takeBytes();
      if (mounted) await VoicePlatform.instance.playClip(clip);
    } on VoiceException catch (e) {
      if (e.kind == VoiceErrorKind.limit) {
        GeminiLive.rest(GeminiLive.available.first);
      }
      _say(e.message);
    } on TimeoutException {
      _say('Gemini took too long to answer.');
    } finally {
      unawaited(live.close());
      if (mounted) setState(() => _loading = null);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final picked = ref.watch(voiceConfigProvider).voiceName;
    final config = ref.read(voiceConfigProvider.notifier);
    Widget radio(bool on) => Icon(
          on
              ? Icons.radio_button_checked_rounded
              : Icons.radio_button_unchecked_rounded,
          color: on ? AppColors.accent : AppColors.checkboxBorder,
          semanticLabel: on ? 'Selected' : null,
        );
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const AiHeader(title: 'Voice'),
            const SizedBox(height: 14),
            GroupCard(children: [
              AiTile(
                title: 'Default',
                subtitle: 'Gemini’s own choice',
                onTap: () => config.setVoice(null),
                trailing: radio(picked == null),
              ),
              for (final (name, style) in geminiVoices)
                AiTile(
                  title: name,
                  subtitle: style,
                  onTap: () => config.setVoice(name),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    _loading == name
                        ? const Padding(
                            padding: EdgeInsets.all(15),
                            child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: AppColors.accent)))
                        : IconButton(
                            tooltip: 'Hear $name',
                            onPressed:
                                _loading == null ? () => _hear(name) : null,
                            icon: const Icon(Icons.play_arrow_rounded,
                                color: AppColors.accentText),
                          ),
                    radio(picked == name),
                  ]),
                ),
            ]),
            const SizedBox(height: 14),
            Text(
              'Each voice you hear for the first time counts toward your Gemini limit, which is small on a free key. If a voice isn’t available on your key, the default is used.',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textMuted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}
