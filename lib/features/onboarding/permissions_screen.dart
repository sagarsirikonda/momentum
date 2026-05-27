import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(),

              // Icon
              const Icon(
                Icons.notifications_outlined,
                size: 48,
                color: AppColors.accent,
              )
                  .animate()
                  .fadeIn(delay: 0.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .scale(
                    begin: const Offset(0.8, 0.8),
                    end: const Offset(1.0, 1.0),
                    delay: 0.ms,
                    duration: 250.ms,
                    curve: Curves.easeInOut,
                  ),

              const SizedBox(height: 28),

              // Title
              Text(
                'Stay on track',
                style: AppTextStyles.headingLarge,
                textAlign: TextAlign.center,
              )
                  .animate()
                  .fadeIn(delay: 80.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.10, end: 0, delay: 80.ms, duration: 250.ms, curve: Curves.easeInOut),

              const SizedBox(height: 20),

              // Description
              Text(
                'Receive reminders when tasks or routines remain unresolved.',
                style: AppTextStyles.bodyLarge,
                textAlign: TextAlign.center,
              )
                  .animate()
                  .fadeIn(delay: 160.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.10, end: 0, delay: 160.ms, duration: 250.ms, curve: Curves.easeInOut),

              const SizedBox(height: 12),

              // Supporting text
              Text(
                'You can adjust this any time in settings.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              )
                  .animate()
                  .fadeIn(delay: 240.ms, duration: 250.ms, curve: Curves.easeInOut)
                  .slideY(begin: 0.10, end: 0, delay: 240.ms, duration: 250.ms, curve: Curves.easeInOut),

              const Spacer(),

              // Buttons
              Column(
                children: [
                  AppButton(
                    label: 'Allow notifications',
                    fullWidth: true,
                    onPressed: () async {
                      await NotificationService.instance.requestPermission();
                      if (context.mounted) context.go('/onboarding/notification-prefs');
                    },
                  )
                      .animate()
                      .fadeIn(delay: 320.ms, duration: 250.ms, curve: Curves.easeInOut)
                      .slideY(begin: 0.10, end: 0, delay: 320.ms, duration: 250.ms, curve: Curves.easeInOut),

                  const SizedBox(height: 12),

                  AppButton.ghost(
                    label: 'Skip for now',
                    fullWidth: true,
                    onPressed: () => context.go('/onboarding/notification-prefs'),
                  )
                      .animate()
                      .fadeIn(delay: 380.ms, duration: 250.ms, curve: Curves.easeInOut),
                ],
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
