import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/daily_reset_service.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/utils/momentum_day.dart';
import 'gemini_live.dart';
import 'voice_config.dart';
import 'voice_platform.dart';
import 'voice_tools.dart';

enum VoicePhase { off, connecting, listening, thinking, speaking, failed }

enum VoiceItemKind { heard, said, card }

/// One line of the conversation on screen.
class VoiceItem {
  final VoiceItemKind kind;
  final String text;
  final VoiceCard? card;
  const VoiceItem.heard(this.text)
      : kind = VoiceItemKind.heard,
        card = null;
  const VoiceItem.said(this.text)
      : kind = VoiceItemKind.said,
        card = null;
  const VoiceItem.card(VoiceCard this.card)
      : kind = VoiceItemKind.card,
        text = '';
}

class VoiceState {
  final VoicePhase phase;

  /// Oldest first. Only kept while the conversation is open.
  final List<VoiceItem> items;
  final bool muted;
  final VoiceException? error;

  /// Started from a widget, so there may be no screen.
  final bool onWidget;

  const VoiceState({
    this.phase = VoicePhase.off,
    this.items = const [],
    this.muted = false,
    this.error,
    this.onWidget = false,
  });

  bool get live => phase != VoicePhase.off && phase != VoicePhase.failed;

  VoiceState copyWith({
    VoicePhase? phase,
    List<VoiceItem>? items,
    bool? muted,
    bool? onWidget,
  }) =>
      VoiceState(
        phase: phase ?? this.phase,
        items: items ?? this.items,
        muted: muted ?? this.muted,
        error: error,
        onWidget: onWidget ?? this.onWidget,
      );
}

/// Runs a conversation: microphone → Gemini → tools → speaker. The sheet, the
/// full screen, the widgets and the notification all show this one state.
class VoiceController extends StateNotifier<VoiceState> {
  VoiceController(this._container,
      {GeminiLive Function()? connect,
      this.widgetSilence = const Duration(seconds: 10),
      this.appSilence = const Duration(seconds: 45),
      this.replyLimit = const Duration(seconds: 90)})
      : _newLive = connect ?? GeminiLive.new,
        super(const VoiceState()) {
    _p
      ..onCommand = _command
      ..onMic = _mic
      ..onLevel = _level
      ..onDrained = _drained
      ..onAudioLost = _audioLost;
  }

  final ProviderContainer _container;
  final GeminiLive Function() _newLive;
  final Duration widgetSilence;
  final Duration appSilence;

  /// A reply that never finishes must not keep the microphone on.
  final Duration replyLimit;
  final _p = VoicePlatform.instance;

  /// 0..1, for the wave. Kept out of the state: it changes 25 times a second.
  final level = ValueNotifier<double>(0);

  GeminiLive? _live;
  StreamSubscription<LiveEvent>? _sub;
  late VoiceTools _tools = _makeTools();
  int _session = 0;

  /// What was said before Gemini was ready, so the first words aren't lost.
  final _early = <Uint8List>[];
  static const _earlyMax = 500; // 20 seconds

  String _model = GeminiLive.models.first;
  String? _missingVoice;
  bool _speakAloud = true;
  bool _replying = false; // audio or words of this turn have arrived
  bool _turnDone = false; // the model has finished this turn
  bool _playing = false; // audio handed over and not yet heard in full
  bool _heardFinal = false; // the last heard line is complete
  bool _endAfterReply = false;
  String _heardBase = ''; // confirmed words; interim words come after these
  int _toolsRunning = 0;
  Timer? _silence;
  Timer? _hardStop;
  Timer? _replyGuard;
  Timer? _lookTimer;
  DateTime _lastLook = DateTime(0);

  VoiceTools _makeTools() => VoiceTools(_container, onCard: _card);

  // ── Start and stop ────────────────────────────────────────────────────────

  /// The Today mic. The caller has checked setup and the permission.
  Future<void> startFromApp() async {
    if (state.live) return;
    _begin(onWidget: false);
    final session = _session;
    if (!await _p.start()) {
      if (session == _session) {
        _fail(const VoiceException(
            VoiceErrorKind.other, 'The microphone could not start.'));
      }
      return;
    }
    await _connect(session);
  }

  /// The widget: Android is already recording.
  Future<void> _startFromWidget() async {
    if (state.live) return;
    _begin(onWidget: true);
    await _connect(_session);
  }

  void _begin({required bool onWidget}) {
    _session++;
    _early.clear();
    _tools = _makeTools();
    _replying = _turnDone = _playing = _heardFinal = _endAfterReply = false;
    _heardBase = '';
    _toolsRunning = 0;
    state = VoiceState(phase: VoicePhase.connecting, onWidget: onWidget);
    _show();
  }

  Future<void> _connect(int session) async {
    try {
      final config = _container.read(voiceConfigProvider.notifier);
      await config.loading;
      final key = await config.readKey();
      if (session != _session || !mounted) return;
      if (key == null) {
        throw const VoiceException(
            VoiceErrorKind.badKey, 'Add your Gemini key in Settings › Voice.');
      }
      if (DailyResetService.instance.isResetPending(
          _container.read(sharedPreferencesProvider),
          _container.read(userSettingsProvider))) {
        throw const VoiceException(VoiceErrorKind.other,
            'A new day has started. Open Momentum first.');
      }
      // Ticks made on other widgets count before anything is read or changed.
      await applyPendingTaskActions(_container.read);

      final settings = _container.read(voiceConfigProvider);
      _speakAloud = settings.speakReplies;
      final live = await _open(key, settings.voiceName, session);
      if (live == null) return;
      _live = live;
      _sub = live.events.listen(_event);
      for (final pcm in _early) {
        live.sendAudio(pcm);
      }
      _early.clear();
      if (state.phase == VoicePhase.connecting) {
        state = state.copyWith(phase: VoicePhase.listening);
      }
      _show();
      _restartSilence();
      // Gemini closes a call after 15 minutes; end calmly before that.
      _hardStop = Timer(const Duration(minutes: 14), stop);
    } on VoiceException catch (e) {
      if (session == _session) _fail(e);
    } catch (e, st) {
      debugPrint('Voice could not start: $e\n$st');
      if (session == _session) {
        _fail(const VoiceException(
            VoiceErrorKind.other, 'Voice could not start.'));
      }
    }
  }

  /// Opens a session, stepping down when a model or voice isn't available.
  Future<GeminiLive?> _open(String key, String? voice, int session) async {
    VoiceException? last;
    for (final model in GeminiLive.available) {
      for (final v in {if (voice != _missingVoice) voice, null}) {
        final live = _newLive();
        try {
          await live.connect(
            key: key,
            setup: GeminiLive.buildSetup(
              model: model,
              instructions: voiceInstructions(momentumToday(), DateTime.now()),
              tools: allVoiceTools,
              voiceName: v,
            ),
          );
          if (session != _session) {
            unawaited(live.close());
            return null;
          }
          _model = model;
          return live;
        } on VoiceException catch (e) {
          unawaited(live.close());
          if (session != _session) return null;
          last = e;
          if (e.kind == VoiceErrorKind.noModel) break; // next model
          if (e.kind == VoiceErrorKind.limit) {
            GeminiLive.rest(model);
            break;
          }
          final aboutVoice = v != null &&
              e.kind == VoiceErrorKind.other &&
              e.message.toLowerCase().contains('voice');
          if (!aboutVoice) rethrow;
          _missingVoice = v; // don't spend a request on it every time
        }
      }
    }
    throw last!;
  }

  /// Ends the conversation. Anything already changed stays changed.
  Future<void> stop() async {
    if (state.phase == VoicePhase.off) return;
    _session++;
    if (_tools.awaitingDelete) _tools.keep(); // no answer means no
    final look = _endLook();
    await _close();
    if (!mounted) return;
    state = const VoiceState();
    await _finish(look);
  }

  void _fail(VoiceException e) {
    _session++;
    if (_tools.awaitingDelete) _tools.keep();
    final onWidget = state.onWidget;
    unawaited(_close());
    state = VoiceState(
      phase: VoicePhase.failed,
      items: state.items,
      error: e,
      onWidget: onWidget,
    );
    unawaited(_finish({
      'mode': 'error',
      'title':
          e.kind == VoiceErrorKind.offline ? 'No connection' : 'Voice stopped',
      'sub':
          e.kind == VoiceErrorKind.offline ? 'Voice needs internet' : e.message,
      'until': _inMs(const Duration(minutes: 1)),
    }));
  }

  /// Clears a failed state once its screen closes.
  void dismiss() {
    if (state.phase == VoicePhase.failed) state = const VoiceState();
  }

  Future<void> _close() async {
    _silence?.cancel();
    _hardStop?.cancel();
    _replyGuard?.cancel();
    _lookTimer?.cancel();
    _early.clear();
    level.value = 0;
    final live = _live;
    _live = null;
    await _sub?.cancel();
    _sub = null;
    await live?.close();
  }

  Future<void> _finish(Map<String, Object?> look) async {
    // The other widgets show the change before Android may end the process.
    await HomeWidgetService.instance.flushNow();
    if (mounted && state.live) return; // started again meanwhile
    await _p.show(look);
    await _p.finish();
  }

  // ── From Android ──────────────────────────────────────────────────────────

  Future<void> _command(String name, int? index) async {
    switch (name) {
      case 'start':
        await _startFromWidget();
      case 'stop':
        await stop();
      case 'undo':
        await undoLast();
      case 'choose':
        await choose(index ?? 0);
      case 'delete':
        await answerDelete(true);
      case 'keep':
        await answerDelete(false);
    }
  }

  void _mic(Uint8List pcm) {
    final live = _live;
    if (live != null && live.isReady) {
      live.sendAudio(pcm);
    } else if (state.phase == VoicePhase.connecting &&
        _early.length < _earlyMax) {
      _early.add(pcm);
    }
  }

  void _level(double rms) {
    // Speech sits around 0.02–0.2; spread that over the wave's height.
    final v = (rms * 7).clamp(0.0, 1.0);
    level.value = level.value * 0.5 + v * 0.5;
  }

  void _drained() {
    _playing = false;
    if (_turnDone) _afterReply();
  }

  void _audioLost() {
    if (!state.live) return;
    if (state.phase == VoicePhase.connecting) {
      _fail(const VoiceException(VoiceErrorKind.other,
          'The microphone is busy. Another app or a call is using it.'));
    } else {
      stop(); // a call came in: get out of the way
    }
  }

  // ── From Gemini ───────────────────────────────────────────────────────────

  void _event(LiveEvent e) {
    if (!mounted || _live == null) return;
    switch (e) {
      case LiveHeard():
        _heard(e);
      case LiveSaid(:final text):
        _tools.questionAsked();
        _reply();
        _guardReply();
        _appendSaid(text);
        _show();
      case LiveAudio(:final pcm):
        _tools.questionAsked();
        _reply();
        _guardReply();
        if (_speakAloud) {
          _playing = true;
          _p.play(pcm);
        }
      case LiveToolCalls(:final calls):
        unawaited(_runTools(calls));
      case LiveInterrupted():
        _p.flush();
        _playing = false;
        _replying = false;
        _turnDone = false;
        _endAfterReply = false;
        state = state.copyWith(phase: VoicePhase.listening);
        _show();
        _restartSilence();
      case LiveTurnComplete():
        // A turn that only called tools isn't the end of the reply.
        if (!_replying) return;
        _turnDone = true;
        if (_playing) {
          _p.playEnd();
        } else {
          _afterReply();
        }
      case LiveClosed(:final error):
        if (error == null) {
          stop();
        } else {
          // "Try again" then goes to the other model.
          if (error.kind == VoiceErrorKind.limit) GeminiLive.rest(_model);
          _fail(error);
        }
    }
  }

  void _heard(LiveHeard e) {
    _restartSilence();
    if (!e.interim) _tools.heard(e.text);

    // Words after a finished reply start a new line, and a new Undo.
    final items = [...state.items];
    final open = items.isNotEmpty &&
        items.last.kind == VoiceItemKind.heard &&
        !_heardFinal;
    if (!open) {
      _heardBase = '';
      _heardFinal = false;
      if (!_tools.awaitingDelete && !_tools.awaitingChoice) _tools.newTurn();
    }
    if (!e.interim) _heardBase += e.text;
    final text = (e.interim ? _heardBase + e.text : _heardBase).trim();
    if (text.isEmpty) return;
    if (open) items.removeLast();
    items.add(VoiceItem.heard(text));
    state = state.copyWith(items: items);
    _show();
  }

  void _reply() {
    if (_replying && state.phase == VoicePhase.speaking) return;
    _replying = true;
    _turnDone = false;
    _heardFinal = true;
    _silence?.cancel();
    state = state.copyWith(phase: VoicePhase.speaking);
    _show();
  }

  void _guardReply() {
    _replyGuard?.cancel();
    _replyGuard = Timer(replyLimit, () {
      if (!state.live || !_replying) return;
      _p.flush();
      _playing = false;
      _afterReply(); // back to listening, where silence ends it
    });
  }

  void _appendSaid(String text) {
    final items = [...state.items];
    if (items.isNotEmpty && items.last.kind == VoiceItemKind.said) {
      final last = items.removeLast();
      items.add(VoiceItem.said(last.text + text));
    } else if (text.trim().isNotEmpty) {
      items.add(VoiceItem.said(text.trimLeft()));
    }
    state = state.copyWith(items: items);
  }

  void _afterReply() {
    _replying = false;
    _turnDone = false;
    if (_endAfterReply) {
      stop();
      return;
    }
    if (_toolsRunning > 0) return;
    // The next thing the model says is a new line.
    state = state.copyWith(phase: VoicePhase.listening);
    _show();
    _restartSilence();
  }

  Future<void> _runTools(List<LiveToolCall> calls) async {
    final session = _session;
    _toolsRunning++;
    _heardFinal = true;
    _silence?.cancel();
    if (state.phase != VoicePhase.speaking) {
      state = state.copyWith(phase: VoicePhase.thinking);
      _show();
    }
    final results = <(LiveToolCall, Map<String, dynamic>)>[];
    try {
      // One after the other: two changes to one task must not cross.
      for (final c in calls) {
        final r = await _tools.run(c.name, c.args);
        if (c.name == 'end_conversation') _endAfterReply = true;
        if (c.name == 'undo_last_change' && r['ok'] == true) _markUndone();
        results.add((c, r));
      }
    } finally {
      _toolsRunning--;
    }
    if (session != _session) return;
    _live?.sendToolResults(results);
    _restartSilence();
    if (_endAfterReply && !_replying) {
      // In case the goodbye was already said, or never comes.
      Timer(const Duration(seconds: 4), () {
        if (session == _session && _endAfterReply && !_replying) stop();
      });
    }
  }

  // ── Cards and taps ────────────────────────────────────────────────────────

  void _card(VoiceCard card) {
    final items = [...state.items];
    // A new answer or question replaces the one it follows from.
    bool replaced(VoiceItem i) => switch (i.card) {
          ChoiceCard() || DeleteCard() => true,
          AnswerCard() => card is AnswerCard &&
              items.indexOf(i) >
                  items.lastIndexWhere((x) => x.kind == VoiceItemKind.heard),
          _ => false,
        };
    items.removeWhere(replaced);
    items.add(VoiceItem.card(card));
    state = state.copyWith(items: items);
    _show();
  }

  void _dropQuestions() => state = state.copyWith(
      items: state.items
          .where((i) => i.card is! ChoiceCard && i.card is! DeleteCard)
          .toList());

  void _tell(Map<String, dynamic> what) {
    _live?.sendText('[The user tapped a button; this is already done, confirm '
        'it in a few words] ${jsonEncode(what)}');
    _restartSilence();
  }

  Future<void> choose(int i) async {
    final r = await _tools.choose(i);
    if (r == null) return;
    // Choosing can lead to "Delete?", which brings its own card.
    if (!_tools.awaitingDelete) {
      state = state.copyWith(
          items: state.items.where((x) => x.card is! ChoiceCard).toList());
    } else {
      _tools.questionAsked(); // it's on screen
    }
    _show();
    _tell(r);
  }

  Future<void> answerDelete(bool yes) async {
    if (!_tools.awaitingDelete) return;
    final r = yes ? await _tools.deleteNow() : _tools.keep();
    _dropQuestions();
    _show();
    _tell({'tapped': yes ? 'Delete' : 'Keep it', 'result': r});
  }

  /// Undo on a change card in the app.
  Future<bool> undo(String undoId) async {
    final r = await _tools.undo(undoId);
    if (r['ok'] == true) {
      state = state.copyWith(items: [
        for (final i in state.items)
          if (i.card case final ChangeCard c when c.undoId == undoId)
            VoiceItem.card(c.asUndone())
          else
            i
      ]);
      _show();
    }
    if (state.live) _tell({'tapped': 'Undo', 'result': r});
    return r['ok'] == true;
  }

  /// Undo on the widget or the notification, also with the app closed.
  Future<void> undoLast() async {
    await applyPendingTaskActions(_container.read);
    final r = await _tools.undoLast();
    final ok = r['ok'] == true;
    if (state.live) {
      if (ok) _markUndone();
      _show();
      _tell({'tapped': 'Undo', 'result': r});
      return;
    }
    await _finish({
      'mode': 'changed',
      'title': ok ? 'Undone' : 'Could not undo',
      'sub': ok
          ? '${(r['undone'] as List).join(', ')} is back to how it was'
          : '${r['error']}',
      'until': _inMs(const Duration(minutes: 1)),
    });
  }

  void _markUndone() {
    // The last batch was undone; its cards are those after the last request
    // that led to a change.
    final items = [...state.items];
    var seen = false;
    for (var i = items.length - 1; i >= 0; i--) {
      final c = items[i].card;
      if (c is ChangeCard && !c.undone) {
        items[i] = VoiceItem.card(c.asUndone());
        seen = true;
      } else if (seen && items[i].kind == VoiceItemKind.heard) {
        break;
      }
    }
    state = state.copyWith(items: items);
  }

  void setMuted(bool on) {
    if (!state.live) return;
    state = state.copyWith(muted: on);
    _p.mute(on);
    if (on) {
      level.value = 0;
      _live?.sendAudioEnd();
      _silence?.cancel();
    } else {
      _restartSilence();
    }
  }

  /// The app opened while the widget was listening: the sheet takes over.
  void moveToApp() {
    if (!state.live || !state.onWidget) return;
    state = state.copyWith(onWidget: false);
    _restartSilence();
  }

  // ── Ending by itself ──────────────────────────────────────────────────────

  /// Nobody speaking for a while ends it; the microphone never stays open.
  void _restartSilence() {
    _silence?.cancel();
    if (!state.live || state.muted && !state.onWidget) {
      // Muted on screen: the user can see it and will come back.
      if (state.live) _silence = Timer(const Duration(minutes: 2), stop);
      return;
    }
    _silence = Timer(state.onWidget ? widgetSilence : appSilence, () {
      if (state.phase == VoicePhase.speaking || _toolsRunning > 0) {
        _restartSilence();
      } else {
        stop();
      }
    });
  }

  // ── What the widget and the notification show ─────────────────────────────

  static int _inMs(Duration d) => DateTime.now().add(d).millisecondsSinceEpoch;

  /// Sends the current card, at most about six times a second.
  void _show() {
    if (!state.live) return;
    final wait = const Duration(milliseconds: 160) -
        DateTime.now().difference(_lastLook);
    _lookTimer?.cancel();
    if (wait <= Duration.zero) {
      _showNow();
    } else {
      _lookTimer = Timer(wait, _showNow);
    }
  }

  void _showNow() {
    if (!state.live) return;
    _lastLook = DateTime.now();
    _p.show(look());
  }

  /// Cards since the user's last words; they are what's on the widget.
  @visibleForTesting
  Map<String, Object?> look() {
    final items = state.items;
    final from = items.lastIndexWhere((i) => i.kind == VoiceItemKind.heard);
    final recent = items.sublist(from < 0 ? 0 : from);
    final cards = [
      for (final i in recent)
        if (i.card != null) i.card!
    ];
    final question = items
        .map((i) => i.card)
        .where((c) => c is ChoiceCard || c is DeleteCard);
    final mode = switch (state.phase) {
      VoicePhase.speaking => 'speaking',
      VoicePhase.thinking => 'thinking',
      _ => 'listening',
    };
    final heard = from < 0 ? '' : items[from].text;

    if (question.isNotEmpty) {
      switch (question.last) {
        case DeleteCard(:final title):
          return {
            'mode': 'delete',
            'title': 'Delete $title?',
            'sub': 'Say yes or no, or tap',
          };
        case ChoiceCard(:final options):
          final same = options.map((o) => o.title).toSet().length == 1;
          return {
            'mode': 'choose',
            'title': same ? 'Which ${options.first.title}?' : 'Which one?',
            'sub': options.length > 2
                ? 'Say it or tap. Also ${options.skip(2).map((o) => same ? o.detail : o.title).join(', ')}'
                : 'Say it or tap',
            'options': [
              for (final o in options.take(2)) same ? o.detail : o.title
            ],
          };
        default:
      }
    }
    final changes = cards.whereType<ChangeCard>().toList();
    if (changes.isNotEmpty) return _changed(changes);
    final answer = cards.whereType<AnswerCard>().lastOrNull;
    if (answer != null) {
      return {
        'mode': mode,
        'title': answer.big,
        'sub': [answer.label, ...answer.lines.take(2)].join('. '),
        'big': true,
      };
    }
    final said = recent
        .where((i) => i.kind == VoiceItemKind.said)
        .map((i) => i.text)
        .lastOrNull;
    return {
      'mode': mode,
      'title': said ?? (heard.isEmpty ? 'Listening' : heard),
      'sub': switch (state.phase) {
        VoicePhase.thinking => 'One moment',
        VoicePhase.speaking => '',
        _ => heard.isEmpty ? 'Go ahead' : 'Listening',
      },
    };
  }

  Map<String, Object?> _changed(List<ChangeCard> changes) {
    final open = changes.where((c) => !c.undone).toList();
    if (open.isEmpty) {
      return {
        'mode': 'changed',
        'title': 'Undone',
        'sub': changes.last.detail,
        'undo': false,
      };
    }
    return {
      'mode': 'changed',
      'title': open.length == 1
          ? open.first.headline
          : '${open.length} changes made',
      'sub': open.length == 1
          ? open.first.detail
          : open.map((c) => c.headline).join(', '),
      'undo': true,
    };
  }

  /// What stays on the widget after the conversation.
  Map<String, Object?> _endLook() {
    final last =
        state.items.map((i) => i.card).whereType<ChangeCard>().toList();
    if (last.isEmpty) return {'mode': 'idle'};
    final l = look();
    // Talked on after the change: Undo still means that change.
    final m = l['mode'] == 'changed' ? l : _changed([last.last]);
    return {...m, 'until': _inMs(const Duration(minutes: 5))};
  }

  @override
  void dispose() {
    _session++;
    unawaited(_close());
    level.dispose();
    super.dispose();
  }
}

/// Lives as long as the app (or a voice session started from the widget).
final voiceControllerProvider =
    StateNotifierProvider<VoiceController, VoiceState>((ref) {
  return VoiceController(ref.container);
});
