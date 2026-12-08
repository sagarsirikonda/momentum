import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class WhatIsMomentumScreen extends StatelessWidget {
  const WhatIsMomentumScreen({super.key});

  static const _beliefs = [
    _Belief(
      statement: 'Tasks do not disappear if ignored.',
      explanation:
          'Skipping something doesn\'t resolve it. Unfinished tasks carry forward until you face them.',
    ),
    _Belief(
      statement: 'A small daily list beats a giant backlog.',
      explanation:
          'Four tasks you can actually do beats forty you\'ll avoid. Momentum limits your list by design.',
    ),
    _Belief(
      statement: 'Recovery isn\'t punishment.',
      explanation:
          'When a task carries over, you get three days to finish it. That window is honesty — it reflects how long things actually take.',
    ),
    _Belief(
      statement: 'Routines are commitments, not tasks.',
      explanation:
          'Sleep, work, exercise — these aren\'t things you complete, they\'re time you reserve. Momentum tracks them separately so your task list stays clean.',
    ),
    _Belief(
      statement: 'Streaks and scores are a mirror, not a judge.',
      explanation:
          'They don\'t punish — they show you what\'s real. A broken streak is information, not failure.',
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
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wordmark
              Center(
                child: Text(
                  'M O M E N T U M',
                  style: AppTextStyles.appTitle.copyWith(
                    fontSize: 14,
                    letterSpacing: 4,
                    color: AppColors.textDisabled,
                  ),
                ),
              ).animate().fadeIn(duration: 250.ms),

              const SizedBox(height: 48),

              // Belief blocks
              ...List.generate(_beliefs.length, (i) {
                return Padding(
                  padding: EdgeInsets.only(
                      bottom: i < _beliefs.length - 1 ? 36 : 0),
                  child: _BeliefBlock(belief: _beliefs[i], index: i),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Data ─────────────────────────────────────────────────────────────────────

class _Belief {
  final String statement;
  final String explanation;
  const _Belief({required this.statement, required this.explanation});
}

// ── Belief block ──────────────────────────────────────────────────────────────

class _BeliefBlock extends StatelessWidget {
  final _Belief belief;
  final int index;

  const _BeliefBlock({required this.belief, required this.index});

  @override
  Widget build(BuildContext context) {
    final delay = Duration(milliseconds: 100 + index * 80);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(belief.statement, style: AppTextStyles.bodyLarge)
            .animate()
            .fadeIn(delay: delay, duration: 250.ms)
            .slideY(
              begin: 0.08,
              end: 0,
              delay: delay,
              duration: 250.ms,
              curve: Curves.easeOut,
            ),
        const SizedBox(height: 10),
        Text(
          belief.explanation,
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ).animate().fadeIn(
              delay: Duration(milliseconds: delay.inMilliseconds + 60),
              duration: 250.ms,
            ),
      ],
    );
  }
}
