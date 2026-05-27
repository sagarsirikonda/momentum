import '../models/recovery_task_model.dart';

class RecoveryTaskLibrary {
  RecoveryTaskLibrary._();

  static const List<RecoveryTaskTemplate> _all = [
    // ── Level 1 — doable, slightly uncomfortable, grounding ───────────────────

    RecoveryTaskTemplate(
      id: 'r1_p1',
      title: 'Take a 15-minute walk outside',
      level: 1,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r1_p2',
      title: 'Drink 8 glasses of water today',
      level: 1,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r1_p3',
      title: 'Do 10 minutes of light stretching',
      level: 1,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r1_m1',
      title: 'Write down 3 things you are grateful for',
      level: 1,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r1_m2',
      title: 'Sit quietly and breathe slowly for 5 minutes',
      level: 1,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r1_m3',
      title: 'Write 5 minutes in a journal — no editing, just thoughts',
      level: 1,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r1_e1',
      title: 'Make your bed and tidy your immediate area',
      level: 1,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r1_e2',
      title: 'Clear and wipe down one surface in your space',
      level: 1,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r1_d1',
      title: 'Stay off social media for 2 hours',
      level: 1,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r1_d2',
      title: 'Turn off all notifications for 1 hour and do one thing',
      level: 1,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r1_di1',
      title: 'Eat one proper, balanced meal today',
      level: 1,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r1_di2',
      title: 'Sleep before midnight tonight',
      level: 1,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r1_r1',
      title: 'Write one honest sentence about why things slipped',
      level: 1,
      category: RecoveryCategory.reflection,
    ),
    RecoveryTaskTemplate(
      id: 'r1_r2',
      title: 'Identify one distraction that cost you time today',
      level: 1,
      category: RecoveryCategory.reflection,
    ),

    // ── Level 2 — corrective, noticeable, intentional ─────────────────────────

    RecoveryTaskTemplate(
      id: 'r2_p1',
      title: 'Go for a 25-minute walk or light jog',
      level: 2,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r2_p2',
      title: 'No screens for 1 hour before bed tonight',
      level: 2,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r2_p3',
      title: 'Get 7 or more hours of sleep tonight',
      level: 2,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r2_m1',
      title: 'Spend 20 minutes on something you have been avoiding',
      level: 2,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r2_m2',
      title: 'Complete one focused task without switching tabs or apps',
      level: 2,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r2_m3',
      title: 'Read for 20 minutes — something useful or meaningful',
      level: 2,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r2_e1',
      title: 'Clean and organise your workspace properly',
      level: 2,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r2_e2',
      title: 'Cook your own meal instead of ordering',
      level: 2,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r2_e3',
      title: 'Do one household chore you have been putting off',
      level: 2,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r2_d1',
      title: 'Go the entire day without opening social media',
      level: 2,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r2_d2',
      title: 'Unsubscribe from 5 email lists or delete 5 unused apps',
      level: 2,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r2_d3',
      title: 'Put your phone in another room for 2 hours while you work',
      level: 2,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r2_di1',
      title: 'Write out your plan for tomorrow before you sleep',
      level: 2,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r2_di2',
      title: 'Wake up within 30 minutes of your intended time',
      level: 2,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r2_di3',
      title: 'Complete the most important task on your list first',
      level: 2,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r2_r1',
      title: 'Write a short paragraph about what went wrong this week',
      level: 2,
      category: RecoveryCategory.reflection,
    ),
    RecoveryTaskTemplate(
      id: 'r2_r2',
      title: 'Identify your biggest time drain and write one fix',
      level: 2,
      category: RecoveryCategory.reflection,
    ),

    // ── Level 3 — serious, confronting, achievable ────────────────────────────

    RecoveryTaskTemplate(
      id: 'r3_p1',
      title: 'Complete 30 minutes of physical activity of your choice',
      level: 3,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r3_p2',
      title: 'Go to bed on time for 2 nights in a row',
      level: 3,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r3_p3',
      title: 'Prepare and eat two proper meals today',
      level: 3,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r3_m1',
      title: 'Spend 1 hour on a meaningful personal or work project',
      level: 3,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r3_m2',
      title: 'Have a real, honest conversation with someone you trust',
      level: 3,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r3_m3',
      title: 'Do one thing today that required courage or discomfort',
      level: 3,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r3_e1',
      title: 'Deep clean one room or space in your home',
      level: 3,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r3_e2',
      title: 'Prepare meals in advance for the next 2 days',
      level: 3,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r3_e3',
      title: 'Reorganise one area of clutter you have been ignoring',
      level: 3,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r3_d1',
      title: 'Take a full 24-hour break from social media',
      level: 3,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r3_d2',
      title: 'Audit your phone — delete clutter and archive old content',
      level: 3,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r3_d3',
      title: 'Turn off all non-essential notifications for 48 hours',
      level: 3,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r3_di1',
      title: 'Follow your schedule without deviation for one full day',
      level: 3,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r3_di2',
      title: 'Complete every item on your task list today',
      level: 3,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r3_r1',
      title: 'Write an honest self-assessment of the past week',
      level: 3,
      category: RecoveryCategory.reflection,
    ),
    RecoveryTaskTemplate(
      id: 'r3_r2',
      title: 'Identify one significant habit you want to change and commit to a first step',
      level: 3,
      category: RecoveryCategory.reflection,
    ),

    // ── Level 4 — heavy, important, grounding ─────────────────────────────────

    RecoveryTaskTemplate(
      id: 'r4_p1',
      title: 'Commit to 3 consecutive days of physical activity',
      level: 4,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r4_p2',
      title: 'Reset your sleep schedule — in bed by 10:30 pm for 3 nights',
      level: 4,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r4_p3',
      title: 'Eat clean, home-prepared food for an entire day',
      level: 4,
      category: RecoveryCategory.physical,
    ),
    RecoveryTaskTemplate(
      id: 'r4_m1',
      title: 'Sit with discomfort for 30 minutes — no distractions, no escapes',
      level: 4,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r4_m2',
      title: 'Write a letter to yourself about what truly matters right now',
      level: 4,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r4_m3',
      title: 'Have an honest conversation about something you have been avoiding',
      level: 4,
      category: RecoveryCategory.mental,
    ),
    RecoveryTaskTemplate(
      id: 'r4_e1',
      title: 'Do a full reset of your living space — every room, every surface',
      level: 4,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r4_e2',
      title: 'Prepare and plan your environment for the week ahead',
      level: 4,
      category: RecoveryCategory.environmental,
    ),
    RecoveryTaskTemplate(
      id: 'r4_d1',
      title: 'Complete a 48-hour break from social media and non-essential apps',
      level: 4,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r4_d2',
      title: 'Do a full digital audit — delete, archive, and simplify everything',
      level: 4,
      category: RecoveryCategory.digital,
    ),
    RecoveryTaskTemplate(
      id: 'r4_di1',
      title: 'Follow a full structured day from your first task to your last',
      level: 4,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r4_di2',
      title: 'Rebuild your weekly plan from scratch with honest priorities',
      level: 4,
      category: RecoveryCategory.discipline,
    ),
    RecoveryTaskTemplate(
      id: 'r4_r1',
      title: 'Write a full, honest reflection of the past 2 weeks — what happened and why',
      level: 4,
      category: RecoveryCategory.reflection,
    ),
  ];

  static List<RecoveryTaskTemplate> forLevel(int level) =>
      _all.where((t) => t.level == level).toList();

  static List<RecoveryTaskTemplate> get all => _all;
}
