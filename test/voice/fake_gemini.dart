import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Speaks the Gemini Live WebSocket protocol on this computer, so the real
/// client, tools and controller can be tested end to end.
class FakeGemini {
  FakeGemini._(this._server);
  final HttpServer _server;
  final received = <Map<String, dynamic>>[];
  final headers = <String, String?>{};
  Uri? requestUri;
  WebSocket? socket;

  /// Set to refuse the setup with this close code and reason.
  (int, String)? Function(Map<String, dynamic> setup)? refuse;

  /// Hold setupComplete back until this completes.
  Future<void>? holdSetup;
  final _news = StreamController<void>.broadcast();

  Uri get uri => Uri.parse('ws://127.0.0.1:${_server.port}/live');

  static Future<FakeGemini> start() async {
    final f = FakeGemini._(await HttpServer.bind('127.0.0.1', 0));
    f._server.listen((r) async {
      f.requestUri = r.uri;
      f.headers['key'] = r.headers.value('x-goog-api-key');
      final ws = await WebSocketTransformer.upgrade(r);
      f.socket = ws;
      ws.listen((m) async {
        final j = jsonDecode(m as String) as Map<String, dynamic>;
        f.received.add(j);
        f._news.add(null);
        if (j['setup'] != null) {
          final no = f.refuse?.call(j['setup'] as Map<String, dynamic>);
          if (no != null) {
            await ws.close(no.$1, no.$2);
            return;
          }
          await f.holdSetup;
          f.send({'setupComplete': {}});
        }
      });
    });
    return f;
  }

  /// Google may use text or binary frames; send binary like the real one can.
  void send(Map<String, dynamic> m) => socket!.add(utf8.encode(jsonEncode(m)));

  void hear(String text) => send({
        'serverContent': {
          'inputTranscription': {'text': text}
        }
      });
  void say(String text, {bool audio = true}) => send({
        'serverContent': {
          'outputTranscription': {'text': text},
          if (audio)
            'modelTurn': {
              'parts': [
                {
                  'inlineData': {
                    'mimeType': 'audio/pcm;rate=24000',
                    'data': base64Encode(Uint8List(480))
                  }
                }
              ]
            }
        }
      });
  void turnComplete() => send({
        'serverContent': {'turnComplete': true}
      });

  /// Calls a tool and waits for the phone's answer.
  Future<Map<String, dynamic>> call(String name,
      [Map<String, dynamic> args = const {}]) async {
    final id = 'c${received.length}-$name';
    send({
      'toolCall': {
        'functionCalls': [
          {'id': id, 'name': name, 'args': args}
        ]
      }
    });
    Map<String, dynamic>? find() {
      for (final m in received) {
        for (final r
            in (m['toolResponse']?['functionResponses'] ?? []) as List) {
          if (r['id'] == id) return (r['response'] as Map).cast();
        }
      }
      return null;
    }

    await waitFor(() => find() != null);
    return find()!;
  }

  Iterable<String> get texts =>
      received.map((m) => m['realtimeInput']?['text']).whereType<String>();
  int get audioChunks =>
      received.where((m) => m['realtimeInput']?['audio'] != null).length;

  Future<void> waitFor(bool Function() ok) async {
    final until = DateTime.now().add(const Duration(seconds: 8));
    while (!ok()) {
      if (DateTime.now().isAfter(until)) throw TimeoutException('waitFor');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> stop() async {
    await socket?.close();
    await _server.close(force: true);
  }
}
