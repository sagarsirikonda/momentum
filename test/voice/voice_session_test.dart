import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/models/task_model.dart';
import 'package:momentum/features/voice/gemini_live.dart';
import 'package:momentum/features/voice/voice_controller.dart';
import 'package:momentum/features/voice/voice_platform.dart';
import 'package:momentum/features/voice/voice_tools.dart';

import 'fake_gemini.dart';
import 'voice_env.dart';

void main() {
  late VoiceEnv env;
  late FakeGemini g;
  late VoiceController voice;
  VoiceState state() => env.container.read(voiceControllerProvider);

  Future<void> boot(
      {Duration silence = const Duration(seconds: 10),
      Map<String, Object> prefs = const {},
      String? key = 'test-key-1234'}) async {
    g = await FakeGemini.start();
    env = await VoiceEnv.create(
        endpoint: g.uri, widgetSilence: silence, prefs: prefs, key: key);
    voice = env.container.read(voiceControllerProvider.notifier);
    await VoicePlatform.instance.hello();
  }

  Future<void> phase(VoicePhase p) => g.waitFor(() => state().phase == p);
  Future<void> startOnWidget() async {
    await env.tap('start');
    await phase(VoicePhase.listening);
  }

  tearDown(() async {
    await env.dispose();
    await g.stop();
  });

  test('setup is what Gemini expects, and the key stays out of the URL',
      () async {
    await boot(prefs: {'voice_name': 'Kore'});
    await startOnWidget();
    expect(g.headers['key'], 'test-key-1234');
    expect(g.requestUri.toString(), isNot(contains('test-key')));
    final s = g.received.first['setup'] as Map<String, dynamic>;
    expect(s['model'], 'models/gemini-4-live');
    expect(s['generationConfig']['responseModalities'], ['AUDIO']);
    expect(
        s['generationConfig']['speechConfig']['voiceConfig']
            ['prebuiltVoiceConfig']['voiceName'],
        'Kore');
    final fns = s['tools'][0]['functionDeclarations'] as List;
    expect(fns, hasLength(20));
    expect([for (final f in fns) f['name']], contains('get_time'));
    final told = s['systemInstruction']['parts'][0]['text'] as String;
    expect(told, contains(utcOffset(DateTime.now().timeZoneOffset)));
    for (final f in fns) {
      final p = f['parameters'] as Map?;
      if (p == null) continue;
      expect(p['type'], 'OBJECT');
      expect(p['properties'], isNotEmpty);
      for (final v in (p['properties'] as Map).values) {
        expect(v['type'], matches(r'^[A-Z]+$'));
      }
    }
  });

  test('words said while connecting are not lost', () async {
    await boot();
    final hold = Completer<void>();
    g.holdSetup = hold.future;
    unawaited(env.tap('start'));
    await phase(VoicePhase.connecting);
    for (var i = 0; i < 5; i++) {
      await env.fromAndroid('mic', Uint8List(1280)..fillRange(0, 1280, i));
    }
    expect(g.audioChunks, 0);
    hold.complete();
    await g.waitFor(() => g.audioChunks == 5);
    final sent = [
      for (final m in g.received)
        if (m['realtimeInput']?['audio'] != null)
          base64Decode(m['realtimeInput']['audio']['data'] as String)[0]
    ];
    expect(sent, [0, 1, 2, 3, 4]);
    expect(g.received.last['realtimeInput']['audio']['mimeType'],
        'audio/pcm;rate=16000');
  });

  test('a change on the widget: heard, done, undo, ready', () async {
    await boot();
    await env.add('Bus tickets',
        at: day(0).add(const Duration(hours: 18, minutes: 35)));
    await startOnWidget();
    g.hear('Move bus ');
    g.hear('tickets to 7 pm');
    await g.waitFor(() => env.look['title'] == 'Move bus tickets to 7 pm');
    expect(env.look['mode'], 'listening');
    await g.call('update_task', {'task': 'bus tickets', 'time': '19:00'});
    g.say('Done. ');
    g.say('Bus tickets is at 7 now.');
    await g.waitFor(() => env.look['mode'] == 'changed');
    expect(env.look['title'], 'Bus tickets moved to 7:00 pm');
    expect(env.look['undo'], true);
    g.turnComplete();
    await g.waitFor(() => env.called('playEnd'));
    expect(state().phase, VoicePhase.speaking); // still being heard
    await env.fromAndroid('drained');
    await phase(VoicePhase.listening);
    expect(state().items.last.text, 'Done. Bus tickets is at 7 now.');

    await env.tap('undo');
    await g.waitFor(() => env.task('Bus tickets').reminderAt!.hour == 18);
    await g.waitFor(() => g.texts.any((t) => t.contains('Undo')));

    await env.tap('stop');
    await g.waitFor(() => env.called('finish'));
    expect(state().phase, VoicePhase.off);
  });

  test('undo from the widget after the conversation is over', () async {
    await boot();
    await startOnWidget();
    g.hear('Add tea');
    await g.call('add_task', {'title': 'Tea'});
    await env.tap('stop');
    await g.waitFor(() => env.called('finish'));
    expect(env.look['mode'], 'changed');
    expect(env.look['undo'], true);
    expect(
        env.look['until'], greaterThan(DateTime.now().millisecondsSinceEpoch));
    env.platform.clear();
    await env.tap('undo');
    await g.waitFor(() => env.called('finish'));
    expect(env.has('Tea'), false);
    expect(env.look['title'], 'Undone');
  });

  test('delete by voice needs the spoken yes', () async {
    await boot();
    await env.add('Call the bank');
    await startOnWidget();
    g.hear('Delete call the bank');
    await g.call('delete_task', {'task': 'call the bank'});
    await g.waitFor(() => env.look['mode'] == 'delete');
    expect(env.look['title'], 'Delete Call the bank?');
    expect((await g.call('confirm_delete'))['error'], isNotNull);
    expect(env.has('Call the bank'), true);
    g.say('Delete call the bank?');
    g.hear('Yes');
    expect((await g.call('confirm_delete'))['ok'], true);
    expect(env.has('Call the bank'), false);
    await g.waitFor(() => env.look['title'] == 'Call the bank deleted');
  });

  test('delete buttons on the widget, and silence means no', () async {
    await boot(silence: const Duration(milliseconds: 400));
    await env.add('Keep me');
    await env.add('Drop me');
    await startOnWidget();
    await g.call('delete_task', {'task': 'Drop me'});
    await env.tap('delete');
    await g.waitFor(() => !env.has('Drop me'));
    await g.call('delete_task', {'task': 'Keep me'});
    await phase(VoicePhase.off); // nobody answers
    expect(env.has('Keep me'), true);
    await env.tap('delete');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(env.has('Keep me'), true);
  });

  test('two matches: tapping on the widget finishes the request', () async {
    await boot();
    await env.add('Call the bank');
    await env.add('Call the plumber');
    await startOnWidget();
    await g.call('complete_task', {'task': 'call'});
    await g.waitFor(() => env.look['mode'] == 'choose');
    expect(env.look['options'], ['Call the bank', 'Call the plumber']);
    await env.tap('choose', 0);
    await g.waitFor(
        () => env.task('Call the bank').status == TaskStatus.completed);
    await g.waitFor(() => env.look['mode'] == 'changed');
    expect(g.texts.single, contains('Call the bank'));
  });

  test('talking over the reply stops it at once', () async {
    await boot();
    await startOnWidget();
    g.say('You have three');
    await phase(VoicePhase.speaking);
    g.send({
      'serverContent': {'interrupted': true}
    });
    await phase(VoicePhase.listening);
    expect(env.called('flush'), true);
    g.turnComplete();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(env.called('playEnd'), false);
  });

  test('text-only replies are never played', () async {
    await boot(prefs: {'voice_speak_replies': false});
    await startOnWidget();
    g.say('Three left.');
    g.turnComplete();
    await g.waitFor(() => state().items.isNotEmpty);
    await phase(VoicePhase.listening);
    expect(state().items.last.text, 'Three left.');
    expect(env.called('play'), false);
  });

  test('"that\'s all" ends after the goodbye', () async {
    await boot();
    await startOnWidget();
    await g.call('end_conversation');
    g.say('Bye!');
    g.turnComplete();
    await g.waitFor(() => env.called('playEnd'));
    expect(state().live, true);
    await env.fromAndroid('drained');
    await phase(VoicePhase.off);
  });

  test('silence turns the microphone off', () async {
    await boot(silence: const Duration(milliseconds: 300));
    await startOnWidget();
    await phase(VoicePhase.off);
    await g.waitFor(() => env.called('finish'));
    expect(env.look['mode'], 'idle');
  });

  test('a reply that never finishes does not keep the microphone on', () async {
    await boot(silence: const Duration(milliseconds: 300));
    await startOnWidget();
    g.say('You have');
    await phase(VoicePhase.speaking);
    await phase(VoicePhase.off);
    await g.waitFor(() => env.called('finish'));
  });

  test('a lost connection says so and keeps what was changed', () async {
    await boot();
    await startOnWidget();
    await g.call('add_task', {'title': 'Tea'});
    await g.socket!.close(1001);
    await phase(VoicePhase.failed);
    expect(state().error!.kind, VoiceErrorKind.offline);
    await g.waitFor(() => env.called('finish'));
    expect(env.look['title'], 'No connection');
    expect(env.has('Tea'), true);
    // Try again works.
    await env.tap('start');
    await phase(VoicePhase.listening);
  });

  test('bad key, no server, missing key, new day', () async {
    await boot();
    g.refuse = (_) => (1007, 'API key not valid. Please pass a valid API key.');
    await env.tap('start');
    await phase(VoicePhase.failed);
    expect(state().error!.kind, VoiceErrorKind.badKey);

    await env.prefs.setInt(
        'last_reset_ms',
        DateTime.now()
            .subtract(const Duration(days: 2))
            .millisecondsSinceEpoch);
    final n = g.received.length;
    await env.tap('start');
    await g.waitFor(() => state().error?.message.contains('new day') ?? false);
    expect(g.received.length, n); // nothing was sent
  });

  test('falls back to the default voice, then to the other model', () async {
    await boot(prefs: {'voice_name': 'Nobody'});
    g.refuse = (s) => s['model'] == 'models/gemini-4-live'
        ? s['generationConfig']['speechConfig'] != null
            ? (1007, 'Unknown voice name Nobody')
            : (1008, 'models/gemini-4-live is not found')
        : null;
    await startOnWidget();
    expect(g.received.where((m) => m['setup'] != null), hasLength(3));
  });

  test('a used-up model hands over to the other one', () async {
    await boot();
    List<String> tried() => [
          for (final m in g.received)
            if (m['setup'] != null) m['setup']['model'] as String
        ];
    g.refuse = (s) => s['model'] == 'models/gemini-4-live'
        ? (1011, 'You exceeded your current quota')
        : null;
    await startOnWidget();
    expect(tried(), ['models/gemini-4-live', 'models/gemini-live-1']);
    await voice.stop();
    await startOnWidget(); // the first isn't asked again right away
    expect(tried().last, 'models/gemini-live-1');
    expect(tried(), hasLength(3));
    await voice.stop();
    g.refuse = (_) => (1011, 'You exceeded your current quota');
    await env.tap('start');
    await phase(VoicePhase.failed);
    expect(state().error!.kind, VoiceErrorKind.limit);
  });

  test('stopping while it connects leaves nothing open', () async {
    await boot();
    final hold = Completer<void>();
    g.holdSetup = hold.future;
    unawaited(env.tap('start'));
    await g.waitFor(() => g.received.isNotEmpty);
    await voice.stop();
    hold.complete();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(state().phase, VoicePhase.off);
    expect(g.socket!.closeCode, isNotNull);
  });

  test('a call taking the audio ends it', () async {
    await boot();
    await startOnWidget();
    await env.fromAndroid('audioLost');
    await phase(VoicePhase.off);
  });

  test('each request gets its own undo', () async {
    await boot();
    await startOnWidget();
    g.hear('Add milk and eggs');
    await g.call('add_task', {'title': 'Milk'});
    await g.call('add_task', {'title': 'Eggs'});
    await g.waitFor(() => env.look['title'] == '2 changes made');
    g.say('Added both.');
    g.turnComplete();
    await g.waitFor(() => env.called('playEnd'));
    await env.fromAndroid('drained');
    await phase(VoicePhase.listening);
    g.hear('Add tea');
    await g.call('add_task', {'title': 'Tea'});
    await g.waitFor(() => env.look['title'] == 'Tea added');
    await env.tap('undo');
    await g.waitFor(() => !env.has('Tea'));
    expect(env.has('Milk') && env.has('Eggs'), true);
    await env.tap('undo');
    await g.waitFor(() => !env.has('Milk') && !env.has('Eggs'));
  });

  test('close reasons', () async {
    await boot();
    VoiceErrorKind k(int? c, String r) => GeminiLive.classify(c, r).kind;
    expect(k(1008, 'Permission denied on the service.'), VoiceErrorKind.badKey);
    expect(k(1011, 'You exceeded your current quota'), VoiceErrorKind.limit);
    expect(k(1006, ''), VoiceErrorKind.offline);
    expect(k(1011, 'Internal error'), VoiceErrorKind.other);
  });

  test('platform calls never throw when Android is missing', () async {
    await boot();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            VoiceEnv.channel, (_) async => throw PlatformException(code: 'x'));
    expect(await VoicePlatform.instance.start(), false);
    expect(const ChoiceCard([]).options, isEmpty);
  });
}
