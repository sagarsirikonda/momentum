import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loaderController;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();

    _loaderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();

    _navTimer = Timer(const Duration(milliseconds: 1500), _navigate);
  }

  void _navigate() {
    if (!mounted) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final onboardingDone = prefs.getBool('onboarding_complete') ?? false;
    final isLoggedIn = prefs.getBool('is_logged_in') ?? false;

    if (!onboardingDone) {
      context.go('/onboarding/philosophy'); // First-time user
    } else if (!isLoggedIn) {
      context.go('/onboarding/account');   // Returning user, logged out
    } else {
      context.go('/home');                 // Returning user, logged in
    }
  }

  @override
  void dispose() {
    _loaderController.dispose();
    _navTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'M O M E N T U M',
                style: AppTextStyles.appTitle,
              ).animate().fadeIn(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  ),

              const SizedBox(height: 32),

              // Loader line — grows from center outward over 1500ms
              AnimatedBuilder(
                animation: _loaderController,
                builder: (context, _) {
                  return Transform.scale(
                    scaleX: _loaderController.value,
                    child: Container(
                      width: screenWidth * 0.6,
                      height: 2,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  );
                },
              ).animate().fadeIn(
                    delay: const Duration(milliseconds: 200),
                    duration: const Duration(milliseconds: 200),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
