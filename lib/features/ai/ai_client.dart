import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import 'ai_config.dart';
import 'ai_tools.dart';

/// A tool the AI called while answering, shown under "How this was worked out".
class AiToolCall {
  final String name;
  final Map<String, dynamic> args;
  const AiToolCall(this.name, this.args);

  String get label {
    final parts = args.entries.map((e) {
      final v = e.value;
      if (v is List) {
        return v
            .map((x) => x is Map ? (x['name'] ?? x).toString() : x.toString())
            .join(', ');
      }
      return v.toString();
    }).where((s) => s.isNotEmpty);
    return '$name(${parts.join(', ')})';
  }
}

class AiAnswer {
  final String text;
  final List<AiToolCall> calls;
  final bool usedSummary; // the model couldn't use tools
  const AiAnswer(this.text, this.calls, {this.usedSummary = false});
}

/// A readable failure. Never includes the key, the question or any data.
class AiException implements Exception {
  final String message;
  const AiException(this.message);
  @override
  String toString() => message;
}

String _systemPrompt(DateTime today) {
  final date = DateFormat('EEEE d MMMM yyyy').format(today);
  final iso = DateFormat('yyyy-MM-dd').format(today);
  return '''
You answer questions about one person's own history in Momentum, a calm app for daily tasks and routines. Today is $date ($iso). A Momentum day ends at the 2:30 AM reset.

What things are:
- Routine: a habit on set weekdays, logged in minutes against a goal.
- Repeating task: a task created from a template every day or on set weekdays.
- Task: a one-off task. Tasks not done roll over as "waiting from earlier" for up to 3 days, with small recovery tasks.
- Score (0-100): tasks up to 50 (weighted by effort), routines up to 40, consistency up to 10 from the streak, plus a small recovery bonus. A streak day needs at least 70% of that day's tasks done.

How to answer:
- Get every number from the tools. Never count, estimate or invent figures yourself.
- When the question names an activity, call find_activity first. If nothing matches, call list_activities and choose by meaning, and say which item you used.
- Routines and tasks are different things. Never treat one as the other.
- If the question matches more than one item (for example a routine and a task), call count_active_days with all of them. Give the combined total first, then one line per item with its type, then how many days had more than one.
- Lead with the answer. Keep it short: 2 to 6 short lines, plain sentences or "- " bullets. No tables, no headings. **Bold** only the key number.
- Be warm and calm. No lectures. Offer one gentle, practical suggestion only when it clearly helps.
- If the data can't answer the question, say so plainly and say what it can show.
- You can only read. If asked to add, change or delete something, explain that Your AI is read only.
''';
}

/// Talks to the chosen provider and runs the read-only tools locally.
/// The conversation is kept in the provider's own message format so
/// follow-up questions keep their context.
class AiConversation {
  final AiConfig config;
  AiToolRunner tools;
  final DateTime today;
  final List<Map<String, dynamic>> _messages = [];
  bool _noTools = false;

  static const _maxSteps = 8;
  static const _timeout = Duration(seconds: 90);

  AiConversation({
    required this.config,
    required this.tools,
    required this.today,
  });

  String get _system {
    final base = _systemPrompt(today);
    if (!_noTools) return base;
    return '$base\nThis model cannot call tools, so here is a summary of the '
        'data as JSON. Answer from it only, and say when it is not enough.\n'
        '${jsonEncode(tools.fallbackSummary())}';
  }

  Future<AiAnswer> ask(String question, String key,
      {void Function(AiToolCall)? onCall}) async {
    final calls = <AiToolCall>[];
    final start = _messages.length;
    _messages.add({'role': 'user', 'content': question});
    try {
      for (var step = 0; step < _maxSteps; step++) {
        final done = config.provider.isAnthropic
            ? await _anthropicStep(key, calls, onCall)
            : await _openAiStep(key, calls, onCall);
        if (done != null) {
          return AiAnswer(done, calls, usedSummary: _noTools);
        }
      }
      throw const AiException(
          'The AI kept asking for data without answering. Try asking more simply.');
    } catch (_) {
      // Leave the conversation as it was so the question can be retried.
      _messages.removeRange(start, _messages.length);
      rethrow;
    }
  }

  // ── OpenAI-compatible (OpenAI, Gemini, xAI, Groq, Custom) ─────────────────

  static List<Map<String, dynamic>> get _openAiTools => [
        for (final t in aiTools)
          {
            'type': 'function',
            'function': {
              'name': t.name,
              'description': t.description,
              'parameters': t.parameters,
            },
          }
      ];

  Future<String?> _openAiStep(String key, List<AiToolCall> calls,
      void Function(AiToolCall)? onCall) async {
    final body = {
      'model': config.effectiveModel,
      'messages': [
        {'role': 'system', 'content': _system},
        ..._messages,
      ],
      if (!_noTools) 'tools': _openAiTools,
      if (!_noTools) 'tool_choice': 'auto',
    };
    final Map<String, dynamic> res;
    try {
      res = await _post(
        '${config.baseUrl}/chat/completions',
        {'Authorization': 'Bearer $key'},
        body,
      );
    } on _ToolsRejected catch (e) {
      if (_noTools) throw AiException('The provider said: ${_short(e.detail)}');
      _noTools = true;
      return null; // retry the same question without tools
    }

    final choices = res['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiException('The provider sent an empty reply.');
    }
    final msg = Map<String, dynamic>.from(choices.first['message'] as Map);
    final toolCalls = msg['tool_calls'];
    if (toolCalls is List && toolCalls.isNotEmpty) {
      _messages.add({
        'role': 'assistant',
        'content': msg['content'],
        'tool_calls': toolCalls,
      });
      for (final c in toolCalls) {
        final fn = (c as Map)['function'] as Map;
        final name = fn['name'].toString();
        final args = _decodeArgs(fn['arguments']);
        final call = AiToolCall(name, args);
        calls.add(call);
        onCall?.call(call);
        final result = await tools.run(name, args);
        _messages.add({
          'role': 'tool',
          'tool_call_id': c['id'],
          'content': jsonEncode(result),
        });
      }
      return null;
    }
    final text = (msg['content'] ?? '').toString().trim();
    _messages.add({'role': 'assistant', 'content': text});
    if (text.isEmpty) throw const AiException('The AI sent an empty answer.');
    return text;
  }

  // ── Anthropic Claude (Messages API) ───────────────────────────────────────

  bool get _claudeFallbacks {
    final m = config.effectiveModel;
    return m.startsWith('claude-opus-5') ||
        m.startsWith('claude-sonnet-5-5') ||
        m.startsWith('claude-fable-5');
  }

  Future<String?> _anthropicStep(String key, List<AiToolCall> calls,
      void Function(AiToolCall)? onCall) async {
    final body = {
      'model': config.effectiveModel,
      'max_tokens': 16000,
      'system': _system,
      'messages': _messages,
      if (!_noTools)
        'tools': [
          for (final t in aiTools)
            {
              'name': t.name,
              'description': t.description,
              'input_schema': t.parameters,
            }
        ],
      // If a safety check declines, let the API retry on a suitable model.
      if (_claudeFallbacks) 'fallbacks': 'default',
    };
    final Map<String, dynamic> res;
    try {
      res = await _post(
        '${config.baseUrl}/messages',
        {
          'x-api-key': key,
          'anthropic-version': '2026-10-21',
          if (_claudeFallbacks)
            'anthropic-beta': 'server-side-fallback-2026-07-01',
        },
        body,
      );
    } on _ToolsRejected catch (e) {
      throw AiException('The provider said: ${_short(e.detail)}');
    }

    if (res['stop_reason'] == 'refusal') {
      throw const AiException(
          "Claude couldn't answer that one. Try asking another way.");
    }
    final content = (res['content'] as List?) ?? const [];
    // Keep every block (thinking included) exactly as sent back.
    _messages.add({'role': 'assistant', 'content': content});

    final uses = content
        .whereType<Map>()
        .where((b) => b['type'] == 'tool_use')
        .toList();
    if (uses.isNotEmpty) {
      final results = <Map<String, dynamic>>[];
      for (final u in uses) {
        final name = u['name'].toString();
        final args = Map<String, dynamic>.from((u['input'] as Map?) ?? const {});
        final call = AiToolCall(name, args);
        calls.add(call);
        onCall?.call(call);
        final result = await tools.run(name, args);
        results.add({
          'type': 'tool_result',
          'tool_use_id': u['id'],
          'content': jsonEncode(result),
          if (result.containsKey('error')) 'is_error': true,
        });
      }
      // All results go back together in one message.
      _messages.add({'role': 'user', 'content': results});
      return null;
    }
    final text = content
        .whereType<Map>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'].toString())
        .join('\n')
        .trim();
    if (text.isEmpty) throw const AiException('The AI sent an empty answer.');
    return text;
  }

  // ── HTTP ──────────────────────────────────────────────────────────────────

  static Map<String, dynamic> _decodeArgs(Object? raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final v = jsonDecode(raw);
        if (v is Map) return Map<String, dynamic>.from(v);
      } catch (_) {}
    }
    return {};
  }

  static Future<Map<String, dynamic>> _post(
      String url, Map<String, String> headers, Map<String, dynamic> body) async {
    final http.Response res;
    try {
      res = await http
          .post(
            Uri.parse(url),
            headers: {'content-type': 'application/json', ...headers},
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const AiException('The provider took too long to reply.');
    } on SocketException {
      throw const AiException("Couldn't reach the provider. Check your connection.");
    } on http.ClientException {
      throw const AiException("Couldn't reach the provider. Check your connection.");
    } on FormatException {
      throw const AiException('The provider URL is not valid.');
    }
    return _decode(res);
  }

  static Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic>? json;
    try {
      final v = jsonDecode(utf8.decode(res.bodyBytes));
      if (v is Map) json = Map<String, dynamic>.from(v);
    } catch (_) {}

    if (res.statusCode >= 200 && res.statusCode < 300 && json != null) {
      return json;
    }
    final detail = _errorText(json);
    final lower = detail.toLowerCase();
    switch (res.statusCode) {
      case 400 || 404 || 422
          when lower.contains('tool') || lower.contains('function'):
        throw _ToolsRejected(detail);
      case 401 || 403:
        throw const AiException('The provider rejected the API key.');
      case 404:
        throw AiException(lower.contains('model')
            ? "The provider doesn't know this model. Pick another in Your AI › Model."
            : 'Nothing found at this address. Check the URL.');
      case 429:
        throw const AiException(
            'The provider says too many requests, or the account is out of credit. Try again later.');
      case >= 500:
        throw const AiException('The provider is having trouble. Try again later.');
      default:
        throw AiException(detail.isEmpty
            ? 'The provider returned an error (${res.statusCode}).'
            : 'The provider said: ${_short(detail)}');
    }
  }

  static String _errorText(Map<String, dynamic>? json) {
    if (json == null) return '';
    final e = json['error'];
    if (e is Map) return (e['message'] ?? '').toString();
    if (e is String) return e;
    return (json['message'] ?? '').toString();
  }

  static String _short(String s) =>
      s.length <= 160 ? s : '${s.substring(0, 157)}…';

  // ── Settings helpers ─────────────────────────────────────────────────────

  /// Sends a tiny request. Returns a status line for the Test connection row.
  static Future<String> test(AiConfig config, String key) async {
    if (config.provider.isAnthropic) {
      try {
        await _post(
          '${config.baseUrl}/messages',
          {'x-api-key': key, 'anthropic-version': '2026-10-21'},
          {
            'model': config.effectiveModel,
            'max_tokens': 1024,
            'messages': [
              {'role': 'user', 'content': 'Reply with the word OK.'}
            ],
          },
        );
      } on _ToolsRejected catch (e) {
        throw AiException('The provider said: ${_short(e.detail)}');
      }
      return 'Connected';
    }
    final url = '${config.baseUrl}/chat/completions';
    final headers = {'Authorization': 'Bearer $key'};
    final body = <String, dynamic>{
      'model': config.effectiveModel,
      'messages': [
        {'role': 'user', 'content': 'Reply with the word OK.'}
      ],
      'tools': [_openAiTools.first],
    };
    try {
      await _post(url, headers, body);
      return 'Connected';
    } on _ToolsRejected {
      body.remove('tools');
      try {
        await _post(url, headers, body);
      } on _ToolsRejected catch (e) {
        throw AiException('The provider said: ${_short(e.detail)}');
      }
      return "Connected · this model can't use tools, so a summary is sent instead";
    }
  }

  /// Model ids the provider offers, for the Model screen.
  static Future<List<String>> listModels(AiConfig config, String key) async {
    final headers = config.provider.isAnthropic
        ? {'x-api-key': key, 'anthropic-version': '2026-10-21'}
        : {'Authorization': 'Bearer $key'};
    final http.Response res;
    try {
      res = await http
          .get(Uri.parse('${config.baseUrl}/models'), headers: headers)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const AiException('The provider took too long to reply.');
    } on SocketException {
      throw const AiException("Couldn't reach the provider. Check your connection.");
    } on http.ClientException {
      throw const AiException("Couldn't reach the provider. Check your connection.");
    } on FormatException {
      throw const AiException('The provider URL is not valid.');
    }
    final json = _decode(res);
    final data = json['data'];
    if (data is! List) return const [];
    final ids = data
        .whereType<Map>()
        .map((m) => (m['id'] ?? '').toString().replaceFirst('models/', ''))
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ids;
  }
}

class _ToolsRejected implements Exception {
  final String detail;
  const _ToolsRejected(this.detail);
}
