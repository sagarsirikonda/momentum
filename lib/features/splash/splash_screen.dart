import 'package:firebase_auth/firebase_auth.dart';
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

  @override
  void initState() {
    super.initState();

    _loaderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();

    _waitAndNavigate();
  }

  Future<void> _waitAndNavigate() async {
    // Wait for both: animation to finish AND Firebase to confirm auth state.
    // authStateChanges().first always emits immediately with the current state,
    // so this never hangs — it just guarantees we don't read a stale null.
    User? firebaseUser;
    await Future.wait([
      Future.delayed(const Duration(milliseconds: 1500)),
      FirebaseAuth.instance.authStateChanges().first.then((user) {
        firebaseUser = user;
      }),
    ]);
    if (mounted) _navigate(firebaseUser);
  }

  void _navigate(User? firebaseUser) {
    final prefs = ref.read(sharedPreferencesProvider);
    final onboardingDone = prefs.getBool('onboarding_complete') ?? false;

    if (!onboardingDone) {
      context.go('/onboarding/philosophy');
    } else if (firebaseUser == null) {
      context.go('/onboarding/account');
    } else {
      context.go('/home');
    }
  }

  @override
  void dispose() {
    _loaderController.dispose();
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
                    // Ease out: quick start, settles softly into full width.
                    scaleX: Curves.easeOutCubic
                        .transform(_loaderController.value),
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
