import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/daily_log_model.dart';
import '../../core/models/recovery_task_model.dart';
import '../../core/models/repeat_template_model.dart';
import '../../core/models/routine_model.dart';
import '../../core/models/streak_model.dart';
import '../../core/models/task_model.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/hive_service.dart';
import '../../core/utils/momentum_day.dart';
import '../stats/insights_data.dart';

/// One read-only tool the AI may call. [parameters] is a JSON schema.
class AiTool {
  final String name;
  final String description;
  final Map<String, dynamic> parameters;
  const AiTool(this.name, this.description, this.parameters);
}

const _dateProp = {
  'type': 'string',
  'description': 'Date as YYYY-MM-DD (Momentum day).',
};

/// Every tool only reads. Nothing here can add, change or delete data.
const aiTools = <AiTool>[
  AiTool(
    'get_today',
    "Today's tasks (done or not, effort, time), routines scheduled today with "
        'minutes logged, score so far, streak, and tasks waiting from earlier days.',
    {'type': 'object', 'properties': {}, 'required': []},
  ),
  AiTool(
    'find_activity',
    'Search routines, repeating tasks and one-off tasks by name. Call this first '
        'whenever the user names an activity. Each match says its type. '
        'If nothing matches, call list_activities and pick by meaning.',
    {
      'type': 'object',
      'properties': {
        'query': {'type': 'string', 'description': 'Words from the question, e.g. "workout".'},
      },
      'required': ['query'],
    },
  ),
  AiTool(
    'list_activities',
    'All routines, repeating tasks, and the most frequent one-off task titles, '
        'each with its type. Use when find_activity finds nothing.',
    {'type': 'object', 'properties': {}, 'required': []},
  ),
  AiTool(
    'get_routine_detail',
    'History of one routine between two dates: days scheduled, days logged, '
        'missed dates, minutes vs goal, start-time drift, best run, by weekday.',
    {
      'type': 'object',
      'properties': {
        'name': {'type': 'string', 'description': 'Routine name as returned by find_activity.'},
        'from': _dateProp,
        'to': _dateProp,
      },
      'required': ['name'],
    },
  ),
  AiTool(
    'get_task_history',
    'History of a task or repeating task by title between two dates: times '
        'planned, done, missed, with dates.',
    {
      'type': 'object',
      'properties': {
        'title': {'type': 'string', 'description': 'Task title as returned by find_activity.'},
        'from': _dateProp,
        'to': _dateProp,
      },
      'required': ['title'],
    },
  ),
  AiTool(
    'count_active_days',
    'Count the days any of several activities was done, counting each day once. '
        'Use when a question matches more than one activity (for example a routine '
        'and a task). Returns each item\'s days, the combined total and the shared days.',
    {
      'type': 'object',
      'properties': {
        'items': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'type': {'type': 'string', 'enum': ['routine', 'repeating_task', 'task']},
              'name': {'type': 'string'},
            },
            'required': ['type', 'name'],
          },
        },
        'from': _dateProp,
        'to': _dateProp,
      },
      'required': ['items'],
    },
  ),
  AiTool(
    'get_overview',
    'The Insights summary for a period: average score and the previous period, '
        'active days, weekday averages, sweet spot (tasks planned vs done), effort '
        'completion, recovery, the task that keeps slipping, routine reliability, '
        'repeat habits and personal bests. Covers finished days only.',
    {
      'type': 'object',
      'properties': {'from': _dateProp, 'to': _dateProp},
      'required': [],
    },
  ),
  AiTool(
    'get_days',
    'Day by day between two dates (at most 62 days): score, streak day, each '
        'task done or not, each routine\'s minutes.',
    {
      'type': 'object',
      'properties': {'from': _dateProp, 'to': _dateProp},
      'required': [],
    },
  ),
  AiTool(
    'compare_periods',
    'Compare two periods side by side: average score, active days, task '
        'completion, routine logging.',
    {
      'type': 'object',
      'properties': {
        'a_from': _dateProp,
        'a_to': _dateProp,
        'b_from': _dateProp,
        'b_to': _dateProp,
      },
      'required': ['a_from', 'a_to', 'b_from', 'b_to'],
    },
  ),
];

/// A frozen copy of the user's on-device data, taken when a question is
/// asked. The tools read only from this.
class AiData {
  final Map<String, DailyLog> logs;
  final List<TaskModel> tasks;
  final List<RoutineModel> routines; // active and archived
  final List<RepeatTemplate> templates;
  final List<RecoveryTask> recovery;
  final StreakData streak;
  final ScoreState score;
  final List<TaskModel> todayTasks;
  final List<RoutineModel> todayRoutines;
  final List<TaskModel> carried;
  final DateTime today;

  AiData({
    required this.logs,
    required this.tasks,
    required this.routines,
    required this.templates,
    required this.recovery,
    required this.streak,
    required this.score,
    required this.todayTasks,
    required this.todayRoutines,
    required this.carried,
    required this.today,
  });

  factory AiData.read(WidgetRef ref) => AiData.from(ref.read);

  /// [read] is `ref.read` or a ProviderContainer's `read` (voice has no ref).
  factory AiData.from(T Function<T>(ProviderListenable<T>) read) {
    final active = read(routinesProvider);
    final archived = HiveService.instance.getArchivedRoutines();
    return AiData(
      logs: read(dailyLogsProvider),
      tasks: read(tasksProvider),
      routines: [...active, ...archived],
      templates: read(repeatTemplatesProvider),
      recovery: read(recoveryTasksProvider),
      streak: read(streakProvider),
      score: read(scoreProvider),
      todayTasks: read(todayTasksProvider),
      todayRoutines: read(todayRoutinesProvider),
      carried: read(carriedOverTasksProvider),
      today: momentumToday(),
    );
  }
}

/// Runs the tools against [AiData]. Results are plain JSON maps.
class AiToolRunner {
  final AiData d;
  AiToolRunner(this.d);

  static final _key = DateFormat('yyyy-MM-dd');
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);
  static DateTime _add(DateTime t, int n) => DateTime(t.year, t.month, t.day + n);
  String _k(DateTime t) => _key.format(t);

  static String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static List<String> _tokens(String s) => s
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.length >= 3)
      .toList();

  /// Loose name match: same letters ignoring case/spaces/dashes, one inside
  /// the other, or a shared word of 3+ letters ("workout" ~ "Morning workout").
  static bool matches(String query, String name) => _matches(query, name);

  static bool _matches(String query, String name) {
    final q = _norm(query), n = _norm(name);
    if (q.isEmpty || n.isEmpty) return false;
    if (q == n) return true;
    if (n.length >= 3 && q.contains(n)) return true;
    if (q.length >= 3 && n.contains(q)) return true;
    final nt = _tokens(name).toSet();
    return _tokens(query).any((w) => nt.any((x) => x == w || (w.length >= 4 && x.startsWith(w))));
  }

  DateTime? _parse(Object? v) {
    if (v is! String) return null;
    try {
      return _day(DateTime.parse(v.trim()));
    } catch (_) {
      return null;
    }
  }

  /// Resolves from/to with defaults (last 30 days up to today), in order,
  /// never past today.
  (DateTime, DateTime) _range(Map args,
      {String fromKey = 'from', String toKey = 'to', int defaultDays = 30}) {
    var to = _parse(args[toKey]) ?? d.today;
    if (to.isAfter(d.today)) to = d.today;
    var from = _parse(args[fromKey]) ?? _add(to, -(defaultDays - 1));
    if (from.isAfter(to)) {
      final t = from;
      from = to;
      to = t;
    }
    return (from, to);
  }

  List<DateTime> _dates(DateTime from, DateTime to) => [
        for (var t = from; !t.isAfter(to); t = _add(t, 1)) t,
      ];

  Future<Map<String, dynamic>> run(String name, Map<String, dynamic> args) async {
    try {
      return switch (name) {
        'get_today' => _today(),
        'find_activity' => _find(args),
        'list_activities' => _list(),
        'get_routine_detail' => _routine(args),
        'get_task_history' => _taskHistory(args),
        'count_active_days' => _countDays(args),
        'get_overview' => _overview(args),
        'get_days' => _days(args),
        'compare_periods' => _compare(args),
        _ => {'error': 'Unknown tool $name'},
      };
    } catch (e) {
      return {'error': 'The tool could not read that: ${e.runtimeType}'};
    }
  }

  // ── Today ─────────────────────────────────────────────────────────────────

  String _effort(TaskEffort e) => switch (e) {
        TaskEffort.low => 'light',
        TaskEffort.medium => 'medium',
        TaskEffort.high => 'high',
      };

  int _minutesOn(RoutineModel r, DateTime day) => r.recentLogs
      .where((s) => _day(s.date) == day)
      .fold(0, (a, s) => a + s.minutesLogged);

  Map<String, dynamic> _today() {
    final t = d.today;
    return {
      'date': _k(t),
      'weekday': _weekdays[t.weekday - 1],
      'scoreSoFar': d.score.today,
      'scoreParts': {
        'tasks': d.score.tasksPoints,
        'routines': d.score.routinesPoints,
        'consistency': d.score.consistencyPoints,
        'recovery': d.score.recoveryPoints,
      },
      'streak': {
        'current': d.streak.current,
        'longest': d.streak.longest,
        'paused': d.streak.isPaused,
      },
      'tasks': [
        for (final x in d.todayTasks)
          {
            'title': x.title,
            'done': x.status == TaskStatus.completed,
            'effort': _effort(x.effort),
            if (x.reminderAt != null)
              'time': DateFormat('h:mm a').format(x.reminderAt!),
            'type': x.templateId != null ? 'repeating_task' : 'task',
          }
      ],
      'routines': [
        for (final r in d.todayRoutines)
          {
            'name': r.name,
            'minutesLogged': _minutesOn(r, t),
            'goalMinutes': r.totalMinutes,
            if (r.plannedTimeLabel != null) 'planned': r.plannedTimeLabel,
          }
      ],
      'waitingFromEarlier': [
        for (final x in d.carried)
          {'title': x.title, 'daysCarried': x.carriedDays ?? 1}
      ],
      'pendingRecoveryTasks': d.recovery
          .where((r) => r.status == RecoveryStatus.pending)
          .map((r) => r.title)
          .toList(),
    };
  }

  // ── Finding activities ────────────────────────────────────────────────────

  /// One-off task titles seen in logs or current tasks, with how often.
  Map<String, ({String title, int count, String first})> _taskTitles() {
    final out = <String, ({String title, int count, String first})>{};
    final keys = d.logs.keys.toList()..sort();
    for (final k in keys) {
      for (final t in d.logs[k]!.tasks) {
        final n = _norm(t.title);
        if (n.isEmpty) continue;
        final cur = out[n];
        out[n] = (
          title: cur?.title ?? t.title,
          count: (cur?.count ?? 0) + 1,
          first: cur?.first ?? k,
        );
      }
    }
    for (final t in d.tasks) {
      final n = _norm(t.title);
      if (n.isEmpty || out.containsKey(n)) continue;
      out[n] = (title: t.title, count: 0, first: _k(_day(t.createdAt)));
    }
    return out;
  }

  RepeatTemplate? _templateFor(String title) {
    final n = _norm(title);
    return d.templates.where((t) => _norm(t.title) == n).firstOrNull;
  }

  String _schedule(RepeatTemplate t) => t.schedule == RepeatSchedule.daily
      ? 'every day'
      : (t.weekdays.toList()..sort()).map((w) => _weekdays[w - 1]).join(', ');

  String _routineDays(RoutineModel r) => r.activeDays.length == 7
      ? 'every day'
      : (r.activeDays.toList()..sort()).map((w) => _weekdays[w - 1]).join(', ');

  Map<String, dynamic> _find(Map args) {
    final q = (args['query'] ?? '').toString();
    final matches = <Map<String, dynamic>>[];
    for (final r in d.routines) {
      if (_matches(q, r.name)) {
        matches.add({
          'type': 'routine',
          'name': r.name,
          'days': _routineDays(r),
          'goalMinutes': r.totalMinutes,
          'since': _k(_day(r.createdAt)),
          if (r.isArchived) 'deletedOn': _k(_day(r.archivedAt!)),
        });
      }
    }
    final templateNames = <String>{};
    for (final t in d.templates) {
      if (_matches(q, t.title)) {
        templateNames.add(_norm(t.title));
        matches.add({
          'type': 'repeating_task',
          'name': t.title,
          'schedule': _schedule(t),
          'paused': t.isPaused,
          'since': _k(_day(t.createdAt)),
        });
      }
    }
    _taskTitles().forEach((n, v) {
      if (templateNames.contains(n) || !_matches(q, v.title)) return;
      matches.add({
        'type': _templateFor(v.title) != null ? 'repeating_task' : 'task',
        'name': v.title,
        'timesSeen': v.count,
        'firstSeen': v.first,
      });
    });
    return {
      'query': q,
      'matches': matches.take(12).toList(),
      if (matches.isEmpty)
        'note': 'No name matched. Call list_activities and choose by meaning.',
    };
  }

  Map<String, dynamic> _list() {
    final titles = _taskTitles().values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    final templateNorms = d.templates.map((t) => _norm(t.title)).toSet();
    return {
      'routines': [
        for (final r in d.routines)
          {
            'name': r.name,
            'days': _routineDays(r),
            'goalMinutes': r.totalMinutes,
            if (r.isArchived) 'deleted': true,
          }
      ],
      'repeatingTasks': [
        for (final t in d.templates)
          {'name': t.title, 'schedule': _schedule(t), 'paused': t.isPaused}
      ],
      'frequentTasks': [
        for (final t in titles
            .where((t) => !templateNorms.contains(_norm(t.title)))
            .take(30))
          {'name': t.title, 'timesSeen': t.count}
      ],
    };
  }

  // ── Routine detail ────────────────────────────────────────────────────────

  RoutineModel? _routineNamed(String name) {
    final n = _norm(name);
    return d.routines.where((r) => _norm(r.name) == n).firstOrNull ??
        d.routines.where((r) => _matches(name, r.name)).firstOrNull;
  }

  /// Momentum days on which the routine had minutes logged.
  Set<DateTime> _routineDoneDays(String name) {
    final r = _routineNamed(name);
    final out = <DateTime>{};
    if (r != null) {
      for (final s in r.recentLogs) {
        if (s.minutesLogged > 0) out.add(_day(s.date));
      }
    }
    // Days recorded in the daily logs (also covers routines since deleted).
    final n = _norm(r?.name ?? name);
    d.logs.forEach((k, log) {
      if (log.routines.any((x) => _norm(x.name) == n && x.totalLoggedMinutes > 0)) {
        final day = _parse(k);
        if (day != null) out.add(day);
      }
    });
    return out;
  }

  Map<String, dynamic> _routine(Map args) {
    final name = (args['name'] ?? '').toString();
    final r = _routineNamed(name);
    final (from, to) = _range(args);
    final done = _routineDoneDays(name);
    if (r == null && done.isEmpty) {
      return {'error': 'No routine named "$name". Call find_activity first.'};
    }

    final created = r == null ? from : _day(r.createdAt);
    final archived = r?.archivedAt == null ? null : _day(r!.archivedAt!);
    final scheduled = <DateTime>[];
    var todayPending = false;
    for (final day in _dates(from, to)) {
      if (day.isBefore(created)) continue;
      if (archived != null && !day.isBefore(archived)) continue;
      if (r != null && !r.activeDays.contains(day.weekday)) continue;
      if (r == null && !done.contains(day)) continue;
      if (day == d.today && !done.contains(day)) {
        todayPending = true; // the day isn't over yet
        continue;
      }
      scheduled.add(day);
    }
    final logged = scheduled.where(done.contains).toList();
    final missed = scheduled.where((x) => !done.contains(x)).toList();
    final extra = done
        .where((x) => !x.isBefore(from) && !x.isAfter(to) && !scheduled.contains(x))
        .length;

    var best = 0, run = 0;
    for (final day in scheduled) {
      run = done.contains(day) ? run + 1 : 0;
      if (run > best) best = run;
    }

    var minutes = 0;
    final drifts = <int>[];
    if (r != null) {
      for (final s in r.recentLogs) {
        final day = _day(s.date);
        if (day.isBefore(from) || day.isAfter(to)) continue;
        minutes += s.minutesLogged;
        final p = r.plannedStart, a = s.actualStart;
        if (p != null && a != null) {
          var diff = (a.hour * 60 + a.minute) - (p.hour * 60 + p.minute);
          if (diff > 720) diff -= 1440;
          if (diff < -720) diff += 1440;
          drifts.add(diff);
        }
      }
    }
    final loggedInRange =
        done.where((x) => !x.isBefore(from) && !x.isAfter(to)).length;

    final byWeekday = <String, Map<String, int>>{};
    for (final day in scheduled) {
      final w = _weekdays[day.weekday - 1];
      final m = byWeekday.putIfAbsent(w, () => {'scheduled': 0, 'logged': 0});
      m['scheduled'] = m['scheduled']! + 1;
      if (done.contains(day)) m['logged'] = m['logged']! + 1;
    }

    return {
      'type': 'routine',
      'name': r?.name ?? name,
      'from': _k(from),
      'to': _k(to),
      if (r != null) 'days': _routineDays(r),
      if (r != null) 'createdOn': _k(created),
      if (archived != null) 'deletedOn': _k(archived),
      'scheduledDays': scheduled.length,
      'loggedDays': logged.length,
      'missedDays': missed.length,
      'missedDates': missed.map(_k).take(60).toList(),
      if (extra > 0) 'loggedOnUnscheduledDays': extra,
      if (todayPending) 'todayNotLoggedYet': true,
      'goalMinutes': r?.totalMinutes,
      'avgMinutesPerLoggedDay':
          loggedInRange == 0 || r == null ? null : (minutes / loggedInRange).round(),
      if (drifts.isNotEmpty)
        'avgStartDriftMinutes':
            (drifts.fold(0, (a, b) => a + b) / drifts.length).round(),
      'bestRunOfScheduledDays': best,
      'byWeekday': byWeekday,
    };
  }

  // ── Task history ──────────────────────────────────────────────────────────

  /// Log entries for a title: exact match first, else loose match.
  List<({DateTime day, String title, bool done})> _taskEntries(String title) {
    final n = _norm(title);
    final exact = <({DateTime day, String title, bool done})>[];
    final loose = <({DateTime day, String title, bool done})>[];
    d.logs.forEach((k, log) {
      final day = _parse(k);
      if (day == null) return;
      for (final t in log.tasks) {
        if (_norm(t.title) == n) {
          exact.add((day: day, title: t.title, done: t.completed));
        } else if (_matches(title, t.title)) {
          loose.add((day: day, title: t.title, done: t.completed));
        }
      }
    });
    return exact.isNotEmpty ? exact : loose;
  }

  Set<DateTime> _taskDoneDays(String title) {
    final out = _taskEntries(title).where((e) => e.done).map((e) => e.day).toSet();
    final n = _norm(title);
    if (d.todayTasks.any((t) =>
        _norm(t.title) == n && t.status == TaskStatus.completed)) {
      out.add(d.today);
    }
    return out;
  }

  Map<String, dynamic> _taskHistory(Map args) {
    final title = (args['title'] ?? '').toString();
    final (from, to) = _range(args, defaultDays: 90);
    final entries = _taskEntries(title)
        .where((e) => !e.day.isBefore(from) && !e.day.isAfter(to))
        .toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    final n = _norm(title);
    final today = d.todayTasks.where((t) => _norm(t.title) == n).firstOrNull;
    if (entries.isEmpty && today == null) {
      return {
        'title': title,
        'error': 'No history for a task with this title in that period.',
      };
    }
    final tpl = _templateFor(title);
    final done = entries.where((e) => e.done).map((e) => _k(e.day)).toList();
    final missed = entries.where((e) => !e.done).map((e) => _k(e.day)).toList();
    final waiting = d.carried.where((t) => _norm(t.title) == n).firstOrNull;
    return {
      'type': tpl != null ? 'repeating_task' : 'task',
      'title': tpl?.title ?? (entries.isNotEmpty ? entries.first.title : title),
      'matchedTitles': entries.map((e) => e.title).toSet().toList(),
      'from': _k(from),
      'to': _k(to),
      if (tpl != null) 'schedule': _schedule(tpl),
      'timesPlanned': entries.length,
      'timesDone': done.length,
      'timesNotDone': missed.length,
      'doneDates': done.take(60).toList(),
      'notDoneDates': missed.take(60).toList(),
      if (today != null && !to.isBefore(d.today))
        'today': today.status == TaskStatus.completed ? 'done' : 'not done yet',
      if (waiting != null) 'waitingFromEarlierDays': waiting.carriedDays ?? 1,
      'note': 'Days when nothing at all was done are not stored, so a task '
          'planned on such a day is not counted.',
    };
  }

  // ── Combining ─────────────────────────────────────────────────────────────

  Map<String, dynamic> _countDays(Map args) {
    final (from, to) = _range(args);
    final items = (args['items'] as List?) ?? const [];
    final perItem = <Map<String, dynamic>>[];
    final dayHits = <DateTime, int>{};
    for (final raw in items) {
      if (raw is! Map) continue;
      final type = (raw['type'] ?? '').toString();
      final name = (raw['name'] ?? '').toString();
      final days = (type == 'routine' ? _routineDoneDays(name) : _taskDoneDays(name))
          .where((x) => !x.isBefore(from) && !x.isAfter(to))
          .toSet();
      for (final x in days) {
        dayHits[x] = (dayHits[x] ?? 0) + 1;
      }
      perItem.add({'type': type, 'name': name, 'daysDone': days.length});
    }
    final shared = dayHits.values.where((v) => v > 1).length;
    return {
      'from': _k(from),
      'to': _k(to),
      'items': perItem,
      'combinedDays': dayHits.length,
      'daysWithMoreThanOne': shared,
    };
  }

  // ── Overview ──────────────────────────────────────────────────────────────

  InsightsData _insights(DateTime from, DateTime to) => InsightsData.compute(
        days: to.difference(from).inDays + 1,
        logs: d.logs,
        tasks: d.tasks,
        recovery: d.recovery,
        routines: d.routines.where((r) => !r.isArchived).toList(),
        templates: d.templates,
        suggestionState: HiveService.instance.getSuggestionState,
        longestStreakEver: d.streak.longest,
        now: _add(to, 1),
      );

  /// Overview covers finished days, so a range ending today ends yesterday.
  (DateTime, DateTime) _finishedRange(Map args,
      {String fromKey = 'from', String toKey = 'to'}) {
    var (from, to) = _range(args, fromKey: fromKey, toKey: toKey);
    final yesterday = _add(d.today, -1);
    if (to.isAfter(yesterday)) to = yesterday;
    if (from.isAfter(to)) from = to;
    return (from, to);
  }

  Map<String, dynamic> _overview(Map args) {
    final (from, to) = _finishedRange(args);
    final x = _insights(from, to);
    final b = x.bests;
    return {
      'from': _k(x.start),
      'to': _k(x.end),
      'days': x.days,
      'activeDays': x.activeDays,
      'avgScore': x.avgScore,
      'previousPeriodAvgScore': x.prevAvgScore,
      'longestRun': x.longestRun,
      'summary': x.reviewSentence,
      'weekdayAvgScore': {
        for (var i = 0; i < 7; i++)
          if (x.weekdayAvg[i] != null) _weekdays[i]: x.weekdayAvg[i]!.round(),
      },
      'sweetSpot': [
        for (var i = 0; i < x.sweetSpot.length; i++)
          {
            'tasksPlanned': InsightsData.sweetSpotLabels[i],
            'days': x.sweetSpot[i].days,
            'planned': x.sweetSpot[i].planned,
            'done': x.sweetSpot[i].done,
          }
      ],
      if (x.sweetSpotSentence != null) 'sweetSpotSummary': x.sweetSpotSentence,
      'effort': {
        for (final e in x.effort.entries)
          _effort(e.key): {'total': e.value.total, 'done': e.value.done}
      },
      'tasksPlanned': x.plannedTasks,
      'tasksDoneOnTheDay': x.doneOnDay,
      'recovery': {
        'assigned': x.recoveryAssigned,
        'done': x.recoveryDone,
        'byLevel': {for (final e in x.recoveryByLevel.entries) '${e.key}': e.value},
      },
      if (x.slippingTitle != null)
        'keepsSlipping': {'title': x.slippingTitle, 'times': x.slippingCount},
      'routines': [
        for (final r in x.routines)
          {
            'name': r.name,
            'scheduledDays': r.scheduledDays,
            'loggedDays': r.loggedDays,
            'avgMinutes': r.avgMinutes,
            'goalMinutes': r.goalMinutes,
            if (r.avgStartDrift != null) 'avgStartDriftMinutes': r.avgStartDrift,
          }
      ],
      'repeatHabits': [
        for (final h in x.habits)
          {
            'title': h.title,
            'added': h.added,
            'offered': h.offered,
            'skippedInARow': h.skippedInARow,
          }
      ],
      'personalBests': {
        if (b.bestDayScore != null) 'bestDayScore': b.bestDayScore,
        if (b.bestDayDate != null) 'bestDayDate': _k(b.bestDayDate!),
        if (b.bestWeekAvg != null) 'bestWeekAvg': b.bestWeekAvg,
        if (b.bestWeekStart != null) 'bestWeekStart': _k(b.bestWeekStart!),
        'longestStreak': b.longestStreak,
        if (b.mostTasks != null) 'mostTasksInADay': b.mostTasks,
        if (b.mostTasksDate != null) 'mostTasksDate': _k(b.mostTasksDate!),
      },
      'currentStreak': d.streak.current,
      'note': "Finished days only. Use get_today for today.",
    };
  }

  Map<String, dynamic> _days(Map args) {
    var (from, to) = _range(args, defaultDays: 14);
    if (to.difference(from).inDays > 61) from = _add(to, -61);
    final days = <Map<String, dynamic>>[];
    final quiet = <String>[];
    for (final day in _dates(from, to)) {
      final log = d.logs[_k(day)];
      if (log == null) {
        if (day != d.today) quiet.add(_k(day));
        continue;
      }
      days.add({
        'date': log.date,
        'weekday': _weekdays[day.weekday - 1],
        'score': log.score,
        'streakDay': log.streakDay,
        'tasks': [
          for (final t in log.tasks) {'title': t.title, 'done': t.completed}
        ],
        'routines': [
          for (final r in log.routines)
            {
              'name': r.name,
              'minutes': r.totalLoggedMinutes,
              'goalMinutes': r.plannedMinutes,
            }
        ],
      });
    }
    return {
      'from': _k(from),
      'to': _k(to),
      'days': days,
      'daysWithNothingDone': quiet,
      if (!to.isBefore(d.today)) 'note': 'Today is not finished; use get_today for it.',
    };
  }

  Map<String, dynamic> _compact(DateTime from, DateTime to) {
    final x = _insights(from, to);
    final routineScheduled = x.routines.fold(0, (a, r) => a + r.scheduledDays);
    final routineLogged = x.routines.fold(0, (a, r) => a + r.loggedDays);
    return {
      'from': _k(x.start),
      'to': _k(x.end),
      'days': x.days,
      'activeDays': x.activeDays,
      'avgScore': x.avgScore,
      'tasksPlanned': x.plannedTasks,
      'tasksDone': x.doneOnDay,
      'routineDaysScheduled': routineScheduled,
      'routineDaysLogged': routineLogged,
    };
  }

  Map<String, dynamic> _compare(Map args) {
    final (aFrom, aTo) = _finishedRange(args, fromKey: 'a_from', toKey: 'a_to');
    final (bFrom, bTo) = _finishedRange(args, fromKey: 'b_from', toKey: 'b_to');
    return {'a': _compact(aFrom, aTo), 'b': _compact(bFrom, bTo)};
  }

  /// A short summary sent in the prompt when the model can't call tools.
  Map<String, dynamic> fallbackSummary() => {
        'today': _today(),
        'last30Days': _overview(const {}),
        'activities': _list(),
      };
}
