import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class HowToUseScreen extends StatelessWidget {
  const HowToUseScreen({super.key});

  static const _sections = [
    _Section(
      label: 'TASKS',
      heading: 'Add what needs to happen today',
      body:
          'Tap + to add a task. Give it a title, set an effort level, and optionally a reminder time. To plan ahead, set a future date — it won\'t show up until that day. Keep the list short.',
      chip: 'Reply to Priya · Medium · Reminder at 2 PM',
    ),
    _Section(
      label: 'PENDING TASKS',
      heading: 'Unfinished tasks follow you forward',
      body:
          'Any task you don\'t complete is automatically moved to the next day. It stays for up to 3 days. Miss it all 3 days and it expires permanently. You don\'t need to do anything — carry-over is automatic.',
      chip: 'Day 1 skipped · Day 2 skipped · Day 3 last chance · expired',
    ),
    _Section(
      label: 'ROUTINES',
      heading: 'Set once, log every day',
      body:
          'Create a routine with a name, start time, and duration. It appears in your today view every day automatically. To log it, tap it and enter how many minutes you actually spent. No need to recreate it — just log it daily.',
      chip: 'Gym: 6 AM · 60 min planned · logged 45 min · partial credit',
    ),
    _Section(
      label: 'SCORES',
      heading: 'Points weighted by how hard you worked',
      body:
          'Your daily score is out of 100: tasks (50 pts), routines (40 pts), consistency (10 pts). Task points are weighted by effort — a hard task carries 3× the weight of an easy one. Completing 1 hard task earns more than completing 2 easy ones.',
      chip: '3 tasks (easy + medium + hard) · complete only hard → earn 25 of 50 task pts',
    ),
    _Section(
      label: 'STREAKS',
      heading: 'Paused before it breaks',
      body:
          'Your streak grows when you complete at least 70% of today\'s tasks. If recovery tasks expire, your streak is paused — not immediately broken. You have 3 days to complete your recovery and resume. Ignore all 3 days and the streak resets to zero.',
      chip: '12-day streak · recovery expires · paused · 3 days ignored · streak resets',
    ),
    _Section(
      label: 'NOTIFICATIONS',
      heading: 'Three kinds of alerts',
      body:
          'Task reminders fire at the exact time you set. Routine reminders fire at the planned start time. When you open the app with a pending task close to expiring, you\'ll get a recovery alert. All notifications respect the quiet hours set in Settings.',
      chip: 'Task: reminder at 3 PM · Routine: alert at 9 AM · Pending task: 1 day left',
    ),
    _Section(
      label: 'DAILY RESET',
      heading: 'Your day ends at 2:30 AM',
      body:
          'At 2:30 AM the app closes out your day — logs your score, carries over unfinished tasks, and starts fresh. If you\'re still awake past midnight, your current day continues until 2:30 AM.',
      chip: 'Still awake at 1 AM? You\'re still on today until 2:30 AM',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('How to use', style: AppTextStyles.headingSmall),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(_sections.length, (i) {
              return _SectionBlock(section: _sections[i], index: i);
            }),
          ),
        ),
      ),
    );
  }
}

// ── Data ─────────────────────────────────────────────────────────────────────

class _Section {
  final String label;
  final String heading;
  final String body;
  final String chip;

  const _Section({
    required this.label,
    required this.heading,
    required this.body,
    required this.chip,
  });
}

// ── Section block ─────────────────────────────────────────────────────────────

class _SectionBlock extends StatelessWidget {
  final _Section section;
  final int index;

  const _SectionBlock({required this.section, required this.index});

  @override
  Widget build(BuildContext context) {
    final delay = Duration(milliseconds: 60 + index * 40);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (index > 0)
          const Divider(color: AppColors.border, height: 48),

        // Label
        Text(
          section.label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.textMuted,
            letterSpacing: 1.5,
          ),
        ).animate().fadeIn(delay: delay, duration: 250.ms),

        const SizedBox(height: 10),

        // Heading
        Text(section.heading, style: AppTextStyles.headingSmall)
            .animate()
            .fadeIn(
              delay: Duration(milliseconds: delay.inMilliseconds + 40),
              duration: 250.ms,
            )
            .slideY(
              begin: 0.08,
              end: 0,
              delay: Duration(milliseconds: delay.inMilliseconds + 40),
              duration: 250.ms,
              curve: Curves.easeOut,
            ),

        const SizedBox(height: 12),

        // Body
        Text(
          section.body,
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ).animate().fadeIn(
              delay: Duration(milliseconds: delay.inMilliseconds + 80),
              duration: 250.ms,
            ),

        const SizedBox(height: 16),

        // Example chip
        Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            section.chip,
            style: AppTextStyles.caption
                .copyWith(color: AppColors.textSecondary),
          ),
        ).animate().fadeIn(
              delay: Duration(milliseconds: delay.inMilliseconds + 120),
              duration: 250.ms,
            ),
      ],
    );
  }
}
