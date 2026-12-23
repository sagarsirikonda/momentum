import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// Why a voice session could not start or stopped.
enum VoiceErrorKind { badKey, limit, offline, noModel, other }

class VoiceException implements Exception {
  final VoiceErrorKind kind;
  final String message;
  const VoiceException(this.kind, this.message);
  @override
  String toString() => message;
}

/// What the model may call, in plain JSON schema.
class LiveTool {
  final String name;
  final String description;
  final Map<String, dynamic> parameters;
  const LiveTool(this.name, this.description, this.parameters);
}

class LiveToolCall {
  final String id;
  final String name;
  final Map<String, dynamic> args;
  const LiveToolCall(this.id, this.name, this.args);
}

/// Everything the server can tell us, already decoded.
sealed class LiveEvent {
  const LiveEvent();
}

/// The words the user is saying. [interim] text replaces the previous interim
/// text; final text is appended.
class LiveHeard extends LiveEvent {
  final String text;
  final bool interim;
  const LiveHeard(this.text, {this.interim = false});
}

class LiveSaid extends LiveEvent {
  final String text;
  const LiveSaid(this.text);
}

/// 16-bit mono PCM at 24 kHz.
class LiveAudio extends LiveEvent {
  final Uint8List pcm;
  const LiveAudio(this.pcm);
}

class LiveToolCalls extends LiveEvent {
  final List<LiveToolCall> calls;
  const LiveToolCalls(this.calls);
}

class LiveInterrupted extends LiveEvent {
  const LiveInterrupted();
}

class LiveTurnComplete extends LiveEvent {
  const LiveTurnComplete();
}

/// The connection ended. [error] is null when we closed it ourselves.
class LiveClosed extends LiveEvent {
  final VoiceException? error;
  const LiveClosed(this.error);
}

/// One Gemini Live conversation over its WebSocket, straight from this phone
/// with the user's own key. The key travels in a header, never in the URL.
class GeminiLive {
  GeminiLive({Uri? endpoint}) : _endpoint = endpoint ?? defaultEndpoint;

  /// Only a test build passes LIVE_URL, to talk to a scripted server.
  static final defaultEndpoint =
      Uri.parse(const String.fromEnvironment('LIVE_URL',
          defaultValue: 'wss://generativelanguage.googleapis.com/ws/'
              'google.ai.generativelanguage.v1beta.GenerativeService'
              '.BidiGenerateContent'));

  /// Tried in order: the second is only used if the first isn't available.
  static const models = ['gemini-4-live', 'gemini-live-1'];

  /// The order matters for free keys: in December 2026 Google lists 20
  /// requests a day for gemini-live-1 and no request limit for gemini-4-live.
  /// A model that reports its limit is left alone for a while and the other
  /// one is used instead.
  static final _resting = <String, DateTime>{};
  static void rest(String model) =>
      _resting[model] = DateTime.now().add(const Duration(minutes: 10));
  @visibleForTesting
  static void forgetLimits() => _resting.clear();

  /// The models worth trying now, best first.
  static List<String> get available {
    final now = DateTime.now();
    final free = [
      for (final m in models)
        if (!(_resting[m]?.isAfter(now) ?? false)) m
    ];
    return free.isEmpty ? models : free;
  }

  final Uri _endpoint;
  WebSocket? _ws;
  bool _closing = false;
  bool _ready = false;
  final _events = StreamController<LiveEvent>();
  Completer<void>? _setup;

  Stream<LiveEvent> get events => _events.stream;
  bool get isReady => _ready;

  static Map<String, dynamic> buildSetup({
    required String model,
    required String instructions,
    required List<LiveTool> tools,
    String? voiceName,
  }) =>
      {
        'setup': {
          'model': 'models/$model',
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            if (voiceName != null)
              'speechConfig': {
                'voiceConfig': {
                  'prebuiltVoiceConfig': {'voiceName': voiceName},
                },
              },
          },
          'systemInstruction': {
            'parts': [
              {'text': instructions}
            ],
          },
          if (tools.isNotEmpty)
            'tools': [
              {
                'functionDeclarations': [
                  for (final t in tools)
                    {
                      'name': t.name,
                      'description': t.description,
                      // Our tools answer at once from the phone. Waiting for
                      // them keeps the model from talking before it knows.
                      'behavior': 'BLOCKING',
                      if ((t.parameters['properties'] as Map?)?.isNotEmpty ??
                          false)
                        'parameters': schema(t.parameters),
                    }
                ],
              }
            ],
          'inputAudioTranscription': <String, dynamic>{},
          'outputAudioTranscription': <String, dynamic>{},
        },
      };

  /// JSON schema → the API's Schema, whose types are upper-case enum names.
  static Map<String, dynamic> schema(Map<String, dynamic> s) => {
        for (final e in s.entries)
          if (e.key == 'type')
            'type': (e.value as String).toUpperCase()
          else if (e.key == 'properties')
            'properties': {
              for (final p in (e.value as Map).entries)
                p.key as String: schema((p.value as Map).cast()),
            }
          else if (e.key == 'items')
            'items': schema((e.value as Map).cast())
          else if (e.key == 'required')
            ...((e.value as List).isEmpty ? const {} : {'required': e.value})
          else
            e.key: e.value,
      };

  /// Opens the connection and waits until Gemini is ready to listen.
  Future<void> connect({
    required String key,
    required Map<String, dynamic> setup,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final ws = await WebSocket.connect(_endpoint.toString(),
          headers: {'x-goog-api-key': key}).timeout(timeout);
      if (_closing) {
        unawaited(ws.close());
        throw const VoiceException(VoiceErrorKind.other, 'Stopped');
      }
      _ws = ws;
      final ready = _setup = Completer<void>();
      ws.listen(_onFrame,
          onError: (Object _) {}, onDone: _onDone, cancelOnError: false);
      ws.add(jsonEncode(setup));
      await ready.future.timeout(timeout);
    } on VoiceException {
      rethrow;
    } on TimeoutException {
      await close();
      throw const VoiceException(
          VoiceErrorKind.offline, 'Gemini took too long to answer.');
    } on WebSocketException catch (_) {
      throw const VoiceException(
          VoiceErrorKind.offline, 'Could not reach Gemini.');
    } on IOException catch (_) {
      throw const VoiceException(VoiceErrorKind.offline, 'No connection.');
    }
  }

  void _onFrame(dynamic frame) {
    final Map<String, dynamic> m;
    try {
      final text = frame is String ? frame : utf8.decode(frame as List<int>);
      m = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return; // not something we understand
    }

    if (m.containsKey('setupComplete')) {
      _ready = true;
      if (!(_setup?.isCompleted ?? true)) _setup!.complete();
    }

    final c = m['serverContent'];
    if (c is Map) {
      final interim = _text(c['interimInputTranscription']);
      if (interim != null) _emit(LiveHeard(interim, interim: true));
      final heard = _text(c['inputTranscription']);
      if (heard != null) _emit(LiveHeard(heard));
      final said = _text(c['outputTranscription']);
      if (said != null) _emit(LiveSaid(said));
      final parts = (c['modelTurn'] is Map) ? c['modelTurn']['parts'] : null;
      if (parts is List) {
        for (final p in parts) {
          final data = p is Map && p['inlineData'] is Map
              ? p['inlineData']['data']
              : null;
          if (data is String && data.isNotEmpty) {
            _emit(LiveAudio(base64Decode(base64.normalize(data))));
          }
        }
      }
      if (c['interrupted'] == true) _emit(const LiveInterrupted());
      if (c['turnComplete'] == true) _emit(const LiveTurnComplete());
    }

    final t = m['toolCall'];
    if (t is Map && t['functionCalls'] is List) {
      _emit(LiveToolCalls([
        for (final f in t['functionCalls'] as List)
          if (f is Map && f['name'] is String)
            LiveToolCall('${f['id'] ?? ''}', f['name'] as String,
                ((f['args'] as Map?) ?? const {}).cast<String, dynamic>()),
      ]));
    }
  }

  static String? _text(dynamic t) {
    final s = t is Map ? t['text'] : null;
    return s is String && s.isNotEmpty ? s : null;
  }

  void _onDone() {
    _ready = false;
    final e = _closing ? null : classify(_ws?.closeCode, _ws?.closeReason);
    if (!(_setup?.isCompleted ?? true)) {
      _setup!.completeError(
          e ?? const VoiceException(VoiceErrorKind.other, 'Stopped'));
      return; // connect() reports it
    }
    _emit(LiveClosed(e));
  }

  /// Turns the server's close code and reason into something we can act on.
  static VoiceException classify(int? code, String? reason) {
    final r = (reason ?? '').toLowerCase();
    if (r.contains('api key') || r.contains('permission denied')) {
      return const VoiceException(VoiceErrorKind.badKey,
          'Google didn\'t accept this key. Check it in Settings › Voice.');
    }
    if (r.contains('quota') ||
        r.contains('rate limit') ||
        r.contains('exhausted') ||
        r.contains('billing')) {
      return const VoiceException(VoiceErrorKind.limit,
          'Your Gemini key has reached its limit for now. Free keys get a new daily limit at midnight Pacific time.');
    }
    if (r.contains('not found') ||
        r.contains('not supported') ||
        r.contains('is not available')) {
      return VoiceException(
          VoiceErrorKind.noModel, reason ?? 'This model isn\'t available.');
    }
    if (code == null || code == 1005 || code == 1006 || code == 1001) {
      return const VoiceException(VoiceErrorKind.offline, 'Connection lost.');
    }
    return VoiceException(VoiceErrorKind.other,
        r.isEmpty ? 'Gemini ended the conversation.' : 'Gemini: $reason');
  }

  void _emit(LiveEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  void _send(Map<String, dynamic> m) {
    if (!_ready || _closing) return;
    try {
      _ws?.add(jsonEncode(m));
    } catch (_) {
      // The close event reports the lost connection.
    }
  }

  /// 16-bit mono PCM at 16 kHz.
  void sendAudio(Uint8List pcm) => _send({
        'realtimeInput': {
          'audio': {
            'data': base64Encode(pcm),
            'mimeType': 'audio/pcm;rate=16000'
          }
        }
      });

  void sendAudioEnd() => _send({
        'realtimeInput': {'audioStreamEnd': true}
      });

  void sendText(String text) => _send({
        'realtimeInput': {'text': text}
      });

  void sendToolResults(List<(LiveToolCall, Map<String, dynamic>)> results) =>
      _send({
        'toolResponse': {
          'functionResponses': [
            for (final (call, r) in results)
              {'id': call.id, 'name': call.name, 'response': r},
          ],
        }
      });

  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    _ready = false;
    try {
      await _ws?.close(1000).timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!_events.isClosed) unawaited(_events.close());
  }
}
