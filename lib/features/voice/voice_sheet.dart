import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import 'gemini_live.dart';
import 'voice_config.dart';
import 'voice_controller.dart';
import 'voice_platform.dart';
import 'voice_tools.dart';
import 'voice_wave.dart';

bool _open = false;

/// The one way into voice from inside the app: walks through setup the first
/// time, then opens the sheet over whatever is on screen and listens.
Future<void> openVoice(BuildContext context, WidgetRef ref) async {
  if (_open) return;
  _open = true;
  try {
    final notifier = ref.read(voiceConfigProvider.notifier);
    await notifier.refresh();
    if (!context.mounted) return;
    if (!ref.read(userSettingsProvider).isPro) {
      await context.push('/settings/voice');
      return;
    }
    if (!ref.read(voiceConfigProvider).hasKey) {
      final ok = await context.push<bool>('/voice/setup');
      if (ok != true || !context.mounted) return;
    }
    if (!ref.read(voiceConfigProvider).consented) {
      final ok = await context.push<bool>('/voice/consent');
      if (ok != true || !context.mounted) return;
    }
    final mic = VoicePlatform.instance;
    if (!await mic.hasMicrophone() && !await mic.askMicrophone()) {
      if (context.mounted) await _microphoneOff(context);
      return;
    }
    if (!context.mounted) return;

    final voice = ref.read(voiceControllerProvider.notifier);
    if (ref.read(voiceControllerProvider).live) {
      voice.moveToApp(); // the widget was already listening
    } else {
      voice.startFromApp();
    }
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      enableDrag: false, // the sheet handles its own drag (up opens it fully)
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.38),
      builder: (_) => const VoiceSheet(),
    );
    // Closed in any way: the microphone goes off.
    await voice.stop();
    voice.dismiss();
  } finally {
    _open = false;
  }
}

Future<void> _microphoneOff(BuildContext context) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Microphone is off', style: AppTextStyles.headingSmall),
        content: Text(
          'Voice needs the microphone. You can allow it in Android\'s settings for Momentum.',
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Not now')),
          TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                VoicePlatform.instance.openAppSettings();
              },
              child: const Text('Open settings')),
        ],
      ),
    );

class VoiceSheet extends ConsumerStatefulWidget {
  const VoiceSheet({super.key});

  @override
  ConsumerState<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<VoiceSheet> {
  bool _full = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // It only listens while it's on screen.
    _lifecycle = AppLifecycleListener(onHide: _close);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route?.isActive ?? false) Navigator.of(context).removeRoute(route!);
  }

  void _dragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v < -200) {
      setState(() => _full = true);
    } else if (v > 200) {
      _full ? setState(() => _full = false) : Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ended by itself (silence, "that's all", a call): the sheet goes too.
    ref.listen(voiceControllerProvider, (_, s) {
      if (s.phase == VoicePhase.off) _close();
    });
    final s = ref.watch(voiceControllerProvider);
    final media = MediaQuery.of(context);
    final room = media.size.height - media.padding.top - 8;

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: AnimatedSize(
        duration: media.disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.bottomCenter,
        child: GestureDetector(
          // Pull up or down from anywhere on the sheet.
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: _dragEnd,
          child: Container(
            width: double.infinity,
            height: _full ? room : null,
            constraints: BoxConstraints(maxHeight: room),
            decoration: const BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius:
                  BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _full = !_full),
                    onVerticalDragEnd: _dragEnd,
                    child: Semantics(
                      button: true,
                      label: _full ? 'Show less' : 'Show the conversation',
                      child: SizedBox(
                        height: 32,
                        child: Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.textMuted,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_full) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                      child: Row(children: [
                        Expanded(
                            child: Text('Voice',
                                style: AppTextStyles.headingSmall)),
                        IconButton(
                          tooltip: 'Voice settings',
                          onPressed: () {
                            final router = GoRouter.of(context);
                            Navigator.of(context).pop();
                            router.push('/settings/voice');
                          },
                          icon: const Icon(Icons.settings_outlined,
                              color: AppColors.textSecondary),
                        ),
                      ]),
                    ),
                    Expanded(child: _Conversation(state: s)),
                  ] else
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                        child: _Latest(state: s),
                      ),
                    ),
                  _Controls(state: s, full: _full),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small sheet: only what matters right now.
class _Latest extends StatelessWidget {
  final VoiceState state;
  const _Latest({required this.state});

  @override
  Widget build(BuildContext context) {
    final items = state.items;
    final from = items.lastIndexWhere((i) => i.kind == VoiceItemKind.heard);
    final recent = items.sublist(from < 0 ? 0 : from);
    final cards = recent.where((i) => i.kind == VoiceItemKind.card).toList();
    final said =
        recent.where((i) => i.kind == VoiceItemKind.said).lastOrNull?.text;
    final heard = from < 0 ? null : items[from].text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.phase == VoicePhase.failed)
          _FailedCard(error: state.error)
        else if (items.isEmpty) ...[
          Text('What do you need?', style: AppTextStyles.headingMedium),
          const SizedBox(height: 4),
          Text('Try “Add call the bank tomorrow at 5”',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
        ] else ...[
          for (final c in cards)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: VoiceCardView(card: c.card!)),
          if (said != null || heard != null)
            Text(said ?? heard!,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.headingSmall
                    .copyWith(fontWeight: FontWeight.w600, height: 1.35)),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The whole conversation, newest at the bottom.
class _Conversation extends StatelessWidget {
  final VoiceState state;
  const _Conversation({required this.state});

  static const _examples = [
    'What’s left today?',
    'Add call the bank tomorrow at 5',
    'Mark Vitamin C done',
    'How often did I work out this month?',
  ];

  @override
  Widget build(BuildContext context) {
    if (state.items.isEmpty && state.phase != VoicePhase.failed) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        children: [
          Text('What do you need?', style: AppTextStyles.headingLarge),
          const SizedBox(height: 6),
          Text('Just say it. For example:',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          for (final e in _examples)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: const BoxDecoration(
                  border: Border(
                      bottom: BorderSide(color: AppColors.borderSubtle))),
              child: Text('“$e”', style: AppTextStyles.bodyLarge),
            ),
        ],
      );
    }
    final rows = <Widget>[
      for (final i in state.items)
        switch (i.kind) {
          VoiceItemKind.heard => Align(
              alignment: Alignment.centerRight,
              child: Container(
                margin: const EdgeInsets.only(left: 40),
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                decoration: const BoxDecoration(
                  color: AppColors.surfacePressed,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(6),
                  ),
                ),
                child: Text(i.text, style: AppTextStyles.bodyLarge),
              ),
            ),
          VoiceItemKind.said => Padding(
              padding: const EdgeInsets.only(right: 24),
              child: Text(i.text.trim(),
                  style: AppTextStyles.headingSmall
                      .copyWith(fontWeight: FontWeight.w600, height: 1.4)),
            ),
          VoiceItemKind.card => VoiceCardView(card: i.card!),
        },
      if (state.phase == VoicePhase.failed) _FailedCard(error: state.error),
    ];
    return ListView.separated(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (_, i) => rows[rows.length - 1 - i],
    );
  }
}

class _Controls extends ConsumerWidget {
  final VoiceState state;
  final bool full;
  const _Controls({required this.state, required this.full});

  String get _status {
    if (state.muted) return 'Microphone off';
    final asks = state.items.map((i) => i.card);
    return switch (state.phase) {
      VoicePhase.connecting => 'Connecting. You can already talk.',
      VoicePhase.thinking => 'One moment',
      VoicePhase.speaking =>
        full ? 'Speaking. Talk any time to interrupt.' : 'Speaking',
      VoicePhase.listening => asks.any((c) => c is DeleteCard)
          ? 'Nothing is deleted until you say yes.'
          : asks.any((c) => c is ChoiceCard)
              ? 'Say it or tap one.'
              : 'Listening',
      _ => 'Not listening',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.read(voiceControllerProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
      child: Row(
        children: [
          _Round(
            icon: state.muted ? Icons.mic_rounded : Icons.mic_off_outlined,
            label: state.muted ? 'Turn microphone on' : 'Mute microphone',
            color: AppColors.surfacePressed,
            iconColor: AppColors.textPrimary,
            onTap: state.live ? () => voice.setMuted(!state.muted) : null,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VoiceWave(
                    phase: state.phase, muted: state.muted, level: voice.level),
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  child: Text(_status,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall),
                ),
              ],
            ),
          ),
          _Round(
            icon: Icons.close_rounded,
            label: 'End',
            color: AppColors.error,
            iconColor: AppColors.onAccent,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _Round extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color iconColor;
  final VoidCallback? onTap;
  const _Round(
      {required this.icon,
      required this.label,
      required this.color,
      required this.iconColor,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Material(
        color: color,
        shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(icon,
                size: 24,
                color: onTap == null ? AppColors.textDisabled : iconColor),
          ),
        ),
      ),
    );
  }
}

// ── Cards ───────────────────────────────────────────────────────────────────

class VoiceCardView extends ConsumerWidget {
  final VoiceCard card;
  const VoiceCardView({super.key, required this.card});

  Widget _box({required Widget child, Color? border, EdgeInsets? padding}) =>
      Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        padding: padding ?? const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          border: Border.all(color: border ?? AppColors.border),
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.read(voiceControllerProvider.notifier);
    final strong =
        AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600);
    switch (card) {
      case final ChangeCard c:
        return _box(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(c.undone ? Icons.undo_rounded : Icons.check_rounded,
                          size: 16,
                          color: c.undone
                              ? AppColors.textSecondary
                              : AppColors.success),
                      const SizedBox(width: 7),
                      Text(c.label,
                          style: AppTextStyles.labelMedium
                              .copyWith(color: AppColors.textSecondary)),
                    ]),
                    const SizedBox(height: 6),
                    Text(c.title, style: strong),
                    const SizedBox(height: 1),
                    Text.rich(
                      TextSpan(children: [
                        if (c.before != null) ...[
                          TextSpan(
                              text: c.before,
                              style: const TextStyle(
                                  decoration: TextDecoration.lineThrough)),
                          const TextSpan(text: ' '),
                        ],
                        TextSpan(text: c.after),
                      ]),
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (!c.undone) ...[
                const SizedBox(width: 12),
                _CardButton(
                  label: 'Undo',
                  color: AppColors.accentWash,
                  border: AppColors.accentBorder,
                  text: AppColors.accentSoftText,
                  onTap: () async {
                    final messenger = ScaffoldMessenger.maybeOf(context);
                    if (!await voice.undo(c.undoId)) {
                      messenger?.showSnackBar(SnackBar(
                          content: Text('“${c.title}” has changed since')));
                    }
                  },
                ),
              ],
            ],
          ),
        );
      case final ChoiceCard c:
        return _box(
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(children: [
              for (final (i, o) in c.options.indexed)
                InkWell(
                  onTap: () => voice.choose(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : const Border(
                                top:
                                    BorderSide(color: AppColors.borderSubtle))),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.title, style: strong),
                            Text(o.detail, style: AppTextStyles.bodySmall),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          size: 20, color: AppColors.textMuted),
                    ]),
                  ),
                ),
            ]),
          ),
        );
      case final DeleteCard c:
        return _box(
          border: AppColors.error,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.delete_outline_rounded,
                    size: 16, color: AppColors.error),
                const SizedBox(width: 7),
                Text('Delete this task?',
                    style: AppTextStyles.labelMedium
                        .copyWith(color: AppColors.error)),
              ]),
              const SizedBox(height: 6),
              Text(c.title, style: strong),
              Text(c.detail,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: _CardButton(
                    label: 'Keep it',
                    color: AppColors.surfacePressed,
                    border: AppColors.border,
                    text: AppColors.textPrimary,
                    onTap: () => voice.answerDelete(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CardButton(
                    label: 'Delete',
                    color: AppColors.error,
                    border: AppColors.error,
                    text: AppColors.onAccent,
                    onTap: () => voice.answerDelete(true),
                  ),
                ),
              ]),
            ],
          ),
        );
      case final AnswerCard c:
        return _box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.label,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(c.big, style: AppTextStyles.numericMedium),
              if (c.lines.isNotEmpty) ...[
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, color: AppColors.borderSubtle)),
                for (final l in c.lines)
                  Text(l,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary)),
              ],
              const SizedBox(height: 8),
              Text('Counted on your phone', style: AppTextStyles.caption),
            ],
          ),
        );
    }
  }
}

class _CardButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color border;
  final Color text;
  final VoidCallback onTap;
  const _CardButton(
      {required this.label,
      required this.color,
      required this.border,
      required this.text,
      required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: border),
            borderRadius: BorderRadius.circular(AppRadii.control)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Center(
              widthFactor: 1,
              child: Text(label,
                  style: AppTextStyles.labelLarge
                      .copyWith(color: text, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
}

class _FailedCard extends ConsumerWidget {
  final VoiceException? error;
  const _FailedCard({required this.error});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = error?.kind == VoiceErrorKind.offline;
    final key = error?.kind == VoiceErrorKind.badKey;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(offline ? 'Connection lost' : 'Voice stopped',
              style: AppTextStyles.headingSmall),
          const SizedBox(height: 4),
          Text(
            offline
                ? 'Voice needs internet. Changes already made are saved on your phone.'
                : error?.message ?? 'Something went wrong.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          AppButton(
            label: key ? 'Voice settings' : 'Try again',
            fullWidth: true,
            onPressed: () {
              if (key) {
                final router = GoRouter.of(context);
                Navigator.of(context).pop();
                router.push('/settings/voice');
              } else {
                ref.read(voiceControllerProvider.notifier).startFromApp();
              }
            },
          ),
        ],
      ),
    );
  }
}

// ── The microphone on Today ─────────────────────────────────────────────────

/// Floats above the bottom bar on Today and steps aside while scrolling down.
class VoiceMicButton extends ConsumerWidget {
  final bool visible;
  const VoiceMicButton({super.key, required this.visible});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: still ? Duration.zero : const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        offset: visible ? Offset.zero : const Offset(0, 1.6),
        child: AnimatedOpacity(
          duration: still ? Duration.zero : const Duration(milliseconds: 160),
          opacity: visible ? 1 : 0,
          child: Tooltip(
            message: 'Talk to Momentum',
            child: Material(
              color: AppColors.surfaceElevated,
              elevation: 6,
              shadowColor: Colors.black,
              shape: const CircleBorder(
                  side: BorderSide(color: AppColors.accent, width: 1.5)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openVoice(context, ref),
                child: const SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(Icons.mic_none_rounded,
                      size: 26, color: AppColors.accentText),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
