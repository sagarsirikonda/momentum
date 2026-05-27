import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';
import '../../shared/widgets/app_button.dart';

class OnboardingCompleteScreen extends ConsumerWidget {
  const OnboardingCompleteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton(
                  label: 'Start using Momentum',
                  fullWidth: true,
                  onPressed: () async {
                    final prefs = ref.read(sharedPreferencesProvider);
                    await prefs.setBool('onboarding_complete', true);
                    await prefs.setBool('is_logged_in', true);
                    ref.read(onboardingCompleteProvider.notifier).state = true;
                    ref.read(isLoggedInProvider.notifier).state = true;
                    if (context.mounted) context.go('/home');
                  },
                ).animate().fadeIn(duration: 250.ms),

                const SizedBox(height: 12),

                Text(
                  'Momentum works best when you use it every day.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ).animate().fadeIn(delay: 100.ms, duration: 250.ms),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
