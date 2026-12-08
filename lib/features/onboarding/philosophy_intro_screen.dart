import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class PhilosophyIntroScreen extends StatelessWidget {
  const PhilosophyIntroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),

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
              )
                  .animate()
                  .fadeIn(
                    delay: 0.ms,
                    duration: 250.ms,
                    curve: Curves.easeInOut,
                  ),

              // Vertically centered main content
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Heading
                    Text(
                      'How this works',
                      style: AppTextStyles.headingLarge,
                    )
                        .animate()
                        .fadeIn(
                          delay: 100.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        )
                        .slideY(
                          begin: 0.12,
                          end: 0,
                          delay: 100.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        ),

                    const SizedBox(height: 24),

                    // Primary body
                    Text(
                      'Tasks do not disappear if ignored.',
                      style: AppTextStyles.bodyLarge,
                    )
                        .animate()
                        .fadeIn(
                          delay: 250.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        )
                        .slideY(
                          begin: 0.12,
                          end: 0,
                          delay: 250.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        ),

                    const SizedBox(height: 12),

                    // Secondary body
                    Text(
                      'Unfinished tasks carry forward until you resolve them. '
                      'This is not about plans — it reflects what\'s real.',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    )
                        .animate()
                        .fadeIn(
                          delay: 400.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        )
                        .slideY(
                          begin: 0.12,
                          end: 0,
                          delay: 400.ms,
                          duration: 250.ms,
                          curve: Curves.easeInOut,
                        ),
                  ],
                ),
              ),

              // Bottom CTA
              Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: AppButton(
                  label: 'Continue',
                  fullWidth: true,
                  onPressed: () => context.go('/onboarding/concepts'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
