import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class ConceptIntroScreen extends StatefulWidget {
  const ConceptIntroScreen({super.key});

  @override
  State<ConceptIntroScreen> createState() => _ConceptIntroScreenState();
}

class _ConceptIntroScreenState extends State<ConceptIntroScreen> {
  final _controller = PageController();
  int _currentPage = 0;

  static const _pages = [
    _ConceptPage(
      icon: Icons.check_circle_outline_rounded,
      label: 'Tasks',
      headline: 'Your daily focus',
      body:
          'Add the things that need to happen today. A small, deliberate list — not everything at once.',
      example: 'Reply to Priya · Finish report · Call bank',
    ),
    _ConceptPage(
      icon: Icons.redo_rounded,
      label: 'Pending tasks',
      headline: 'Unfinished tasks follow you',
      body:
          'Any task you don\'t complete moves to the next day automatically. Skip it for 3 days and it expires permanently.',
      example: 'Day 1 skipped · Day 2 · Day 3 last chance · Gone',
    ),
    _ConceptPage(
      icon: Icons.restore_rounded,
      label: 'Recovery tasks',
      headline: 'The app helps you recover',
      body:
          'When your performance dips, Momentum generates a set of small reset tasks. Complete them to restore your momentum and get back on track.',
      example: 'Jogging for 15 minutes · Clean your desk · Take a break',
    ),
    _ConceptPage(
      icon: Icons.loop_rounded,
      label: 'Routines',
      headline: 'Set once, shows up every day',
      body:
          'Routines are recurring time blocks — sleep, work, gym. Set them up once and they appear every day. Just log whether you kept them.',
      example: 'Work: 9 AM – 6 PM · appears every weekday · log it daily',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_currentPage < _pages.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      context.go('/onboarding/account');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _pages.length - 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (_, i) => _ConceptPageView(page: _pages[i]),
              ),
            ),

            const SizedBox(height: 16),

            // Page dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pages.length, (i) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _currentPage == i ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _currentPage == i
                        ? AppColors.accent
                        : AppColors.textMuted,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),

            const SizedBox(height: 24),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: AppButton(
                label: isLast ? 'Got it' : 'Next',
                fullWidth: true,
                onPressed: _next,
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

// ── Data class ───────────────────────────────────────────────────────────────

class _ConceptPage {
  final IconData icon;
  final String label;
  final String headline;
  final String body;
  final String example;

  const _ConceptPage({
    required this.icon,
    required this.label,
    required this.headline,
    required this.body,
    required this.example,
  });
}

// ── Page content ─────────────────────────────────────────────────────────────

class _ConceptPageView extends StatelessWidget {
  final _ConceptPage page;
  const _ConceptPageView({required this.page});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon container
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(page.icon, size: 30, color: AppColors.accent),
          )
              .animate()
              .fadeIn(duration: 250.ms)
              .slideY(begin: 0.1, end: 0, duration: 250.ms, curve: Curves.easeOut),

          const SizedBox(height: 24),

          // Label
          Text(
            page.label.toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textMuted,
              letterSpacing: 1.5,
            ),
          )
              .animate()
              .fadeIn(delay: 60.ms, duration: 250.ms),

          const SizedBox(height: 10),

          // Headline
          Text(page.headline, style: AppTextStyles.headingLarge)
              .animate()
              .fadeIn(delay: 100.ms, duration: 250.ms)
              .slideY(
                begin: 0.1,
                end: 0,
                delay: 100.ms,
                duration: 250.ms,
                curve: Curves.easeOut,
              ),

          const SizedBox(height: 16),

          // Body
          Text(
            page.body,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          )
              .animate()
              .fadeIn(delay: 160.ms, duration: 250.ms)
              .slideY(
                begin: 0.08,
                end: 0,
                delay: 160.ms,
                duration: 250.ms,
                curve: Curves.easeOut,
              ),

          const SizedBox(height: 28),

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
              page.example,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          )
              .animate()
              .fadeIn(delay: 220.ms, duration: 250.ms),
        ],
      ),
    );
  }
}
