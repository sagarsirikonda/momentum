import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/models/task_model.dart';
import 'package:momentum/features/voice/voice_tools.dart';

import 'voice_env.dart';

void main() {
  late VoiceEnv env;
  late VoiceTools tools;
  late List<VoiceCard> cards;

  setUp(() async {
    env = await VoiceEnv.create();
    cards = [];
    tools = VoiceTools(env.container,
        onCard: cards.add, confirmWait: const Duration(milliseconds: 150));
  });
  tearDown(() => env.dispose());

  test('tells the time from the phone, in its own time zone', () async {
    final before = DateTime.now();
    final r = await tools.run('get_time', {});
    final now = DateTime.now();
    String hm(DateTime d) =>
        '${'${d.hour}'.padLeft(2, '0')}:${'${d.minute}'.padLeft(2, '0')}';
    expect([hm(before), hm(now)], contains(r['time24']));
    expect(r['timeZone'], utcOffset(now.timeZoneOffset));
    expect(utcOffset(const Duration(hours: 5, minutes: 30)), 'UTC+05:30');
    expect(utcOffset(-const Duration(hours: 3, minutes: 30)), 'UTC-03:30');
    expect(utcOffset(Duration.zero), 'UTC+00:00');

    final told = voiceInstructions(
        DateTime(2026, 12, 23), DateTime(2026, 12, 23, 17, 42));
    expect(told, contains('5:42 PM on Wednesday 23 December 2026'));
  });

  test('adds to today by default, saves it, and undoes it', () async {
    final r = await tools.run('add_task', {'title': 'Call mom'});
    expect(r['ok'], true);
    expect(env.task('Call mom').addedToday, true);
    expect(env.task('Call mom').effort, TaskEffort.medium);
    expect(env.saved, contains('Call mom'));
    expect((await tools.run('undo_last_change', {}))['ok'], true);
    expect(env.saved, isNot(contains('Call mom')));
    expect((await tools.run('undo_last_change', {}))['error'], isNotNull);
  });

  test('adds on another day with a time', () async {
    await tools.run('add_task', {
      'title': 'Call the bank',
      'date': iso(day(1)),
      'time': '17:00',
      'effort': 'high'
    });
    final t = env.task('Call the bank');
    expect(t.addedToday, false);
    expect(t.scheduledDate, day(1));
    expect(t.reminderAt, day(1).add(const Duration(hours: 17)));
    expect(t.effort, TaskEffort.high);
    expect((cards.single as ChangeCard).after, 'Tomorrow, 5:00 PM');
  });

  test('refuses duplicates, past days and malformed values', () async {
    await env.add('Milk');
    for (final a in [
      {'title': ' milk '},
      {'title': 'X', 'date': iso(day(-1))},
      {'title': 'X', 'date': '2026-02-31'},
      {'title': 'X', 'date': 'tomorrow'},
      {'title': 'X', 'time': '25:00'},
      {'title': '  '},
    ]) {
      expect((await tools.run('add_task', a))['error'], isNotNull,
          reason: '$a');
    }
    expect(env.tasks, hasLength(1));
    expect(cards, isEmpty);
  });

  test('changes only the time, keeps notes, and undo restores all', () async {
    final before = await env.add('Bus tickets',
        at: day(0).add(const Duration(hours: 18, minutes: 35)),
        notes: 'private note');
    final r = await tools
        .run('update_task', {'task': 'bus tickets', 'time': '19:00'});
    expect(r['ok'], true);
    expect('$r', isNot(contains('private note')));
    final t = env.task('Bus tickets');
    expect((t.reminderAt!.hour, t.reminderAt!.minute), (19, 0));
    expect(t.notes, 'private note');
    final c = cards.single as ChangeCard;
    expect(c.before, '6:35 PM');
    expect(c.after, 'to 7:00 PM today');
    expect(c.headline, 'Bus tickets moved to 7:00 pm');
    await tools.undo(c.undoId);
    expect(env.task('Bus tickets').toJson(), before.toJson());
  });

  test('moves days, renames, changes effort, removes the time', () async {
    await env.add('Gym', at: day(0).add(const Duration(hours: 8)));
    await tools.run('update_task', {'task': 'Gym', 'date': iso(day(2))});
    expect(env.task('Gym').scheduledDate, day(2));
    expect(env.task('Gym').addedToday, false);
    expect(env.task('Gym').reminderAt, day(2).add(const Duration(hours: 8)));
    await tools.run('update_task', {'task': 'Gym', 'date': iso(day(0))});
    expect(env.task('Gym').addedToday, true);
    expect(env.task('Gym').scheduledDate, null);
    await tools.run('update_task',
        {'task': 'Gym', 'new_title': 'Leg day', 'effort': 'high'});
    expect(env.task('Leg day').effort, TaskEffort.high);
    await tools.run('update_task', {'task': 'Leg day', 'remove_time': true});
    expect(env.task('Leg day').reminderAt, null);
    final n = cards.length;
    final same =
        await tools.run('update_task', {'task': 'Leg day', 'effort': 'high'});
    expect(same['note'], isNotNull);
    expect(cards.length, n);
  });

  test('a waiting task: today, another day, and done', () async {
    for (final t in ['A one', 'B two', 'C three']) {
      await env.add(t, status: TaskStatus.carriedOver, carried: 2);
    }
    await tools.run('update_task', {'task': 'A one', 'date': iso(day(0))});
    expect(env.task('A one').status, TaskStatus.pending);
    expect(env.task('A one').addedToday, true);
    expect(env.task('A one').carriedDays, 2); // as in the app
    await tools.run('update_task', {'task': 'B two', 'date': iso(day(3))});
    expect(env.task('B two').carriedDays, null);
    expect(env.task('B two').scheduledDate, day(3));
    await tools.run('complete_task', {'task': 'C three'});
    expect(env.task('C three').status, TaskStatus.completed);
    expect(env.task('C three').addedToday, true);
    await tools.undoLast();
    expect(env.task('B two').scheduledDate, null); // one breath, one undo
    expect(env.task('C three').status, TaskStatus.carriedOver);
    expect(env.task('C three').carriedDays, 2);
  });

  test('done and not done re-check the streak, and undo does too', () async {
    await env.add('Vitamin C');
    await tools.run('complete_task', {'task': 'vitamin c'});
    expect(env.task('Vitamin C').status, TaskStatus.completed);
    expect(env.streakActive, 1);
    await tools.undoLast();
    expect(env.task('Vitamin C').status, TaskStatus.pending);
    expect(env.streakRevoked, 1);
    expect((await tools.run('uncomplete_task', {'task': 'Vitamin C'}))['error'],
        isNotNull);
  });

  test('two matches ask, and a tap runs the same request', () async {
    await env.add('Call the bank');
    await env.add('Call the plumber');
    final r = await tools.run('complete_task', {'task': 'call'});
    expect(r['needs_choice'], true);
    expect(env.tasks.every((t) => t.status == TaskStatus.pending), true);
    expect((cards.single as ChoiceCard).options, hasLength(2));
    await tools.choose(1);
    expect(env.task('Call the plumber').status, TaskStatus.completed);
    expect(env.task('Call the bank').status, TaskStatus.pending);
    expect(await tools.choose(0), null);
  });

  group('delete', () {
    setUp(() => env.add('Call the bank'));

    test('never without a yes', () async {
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      final r = await tools.run('delete_task', {'task': 'Call the bank'});
      expect(r['needs_yes'], true);
      expect(env.has('Call the bank'), true);
      // The model confirming on its own is refused.
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      // So are words from before the question.
      tools.heard('yes delete call the bank');
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      tools.questionAsked();
      tools.heard('hmm what was it');
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      tools.heard("no don't, yes keep it");
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      expect(env.saved, contains('Call the bank'));
    });

    test('with a yes that arrives late, and undo brings it back', () async {
      await tools.run('delete_task', {'task': 'Call the bank'});
      tools.questionAsked();
      final done = tools.run('confirm_delete', {});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      tools.heard(' Ye');
      tools.heard('s.');
      expect((await done)['ok'], true);
      expect(env.saved, isEmpty);
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      await tools.undoLast();
      expect(env.saved, contains('Call the bank'));
    });

    test('no keeps it, and closes the question', () async {
      await tools.run('delete_task', {'task': 'Call the bank'});
      tools.questionAsked();
      await tools.run('cancel_delete', {});
      tools.heard('yes');
      expect((await tools.run('confirm_delete', {}))['error'], isNotNull);
      expect(env.has('Call the bank'), true);
    });
  });

  test('yes and no', () {
    for (final s in [
      'Yes.',
      'yeah sure',
      'Delete it',
      'ok',
      'haan',
      'go ahead',
      'అవును'
    ]) {
      expect(VoiceTools.isYes(s), true, reason: s);
    }
    for (final s in [
      '',
      'no',
      'yes no wait',
      'don’t',
      "do not delete",
      'keep it',
      'not yet',
      'delete call the bank',
      'yesterday',
      'token'
    ]) {
      expect(VoiceTools.isYes(s), false, reason: s);
    }
  });

  test('undo leaves alone what changed since', () async {
    await env.add('Milk');
    await tools.run('update_task', {'task': 'Milk', 'effort': 'high'});
    await tools.run('complete_task', {'task': 'Milk'});
    final first = cards.first as ChangeCard;
    expect((await tools.undo(first.undoId))['error'], isNotNull);
    expect(env.task('Milk').status, TaskStatus.completed);
  });

  test('undo survives the app being closed', () async {
    await tools.run('add_task', {'title': 'Tea'});
    final later = VoiceTools(env.container, onCard: (_) {});
    expect((await later.undoLast())['ok'], true);
    expect(env.has('Tea'), false);
  });

  test('answers use the phone\'s own numbers', () async {
    final today = DateTime(2026, 12, 23);
    final c = VoiceTools.answerCard(
        'count_active_days',
        {
          'from': '2026-11-18',
          'to': '2026-12-23',
          'items': [
            {'type': 'routine', 'name': 'Workout', 'daysDone': 15},
            {'type': 'repeating_task', 'name': 'Workout', 'daysDone': 3},
          ],
          'combinedDays': 18,
          'daysWithMoreThanOne': 0,
        },
        today)!;
    expect(c.label, 'Workout since 18 Nov');
    expect(c.big, '18 days');
    expect(c.lines, ['Routine: 15 days', 'Repeating task: 3 days']);
    expect(VoiceTools.answerCard('get_routine_detail', {'error': 'x'}, today),
        null);
    // Every read tool runs on real data without throwing.
    await env.add('Milk', notes: 'secret');
    for (final t in allVoiceTools.skip(voiceTaskTools.length)) {
      final r = await tools
          .run(t.name, {'query': 'milk', 'name': 'milk', 'title': 'milk'});
      expect('${r['error']}', isNot(contains('could not read')),
          reason: t.name);
      expect('$r', isNot(contains('secret')), reason: t.name);
    }
    expect('${await tools.run('list_tasks', {})}', isNot(contains('secret')));
  });
}
