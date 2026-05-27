import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_text_field.dart';

enum _AuthMode { signIn, signUp }

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  _AuthMode _mode = _AuthMode.signIn;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _afterAuth() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool('is_logged_in', true);
    ref.read(isLoggedInProvider.notifier).state = true;
    final onboardingDone = prefs.getBool('onboarding_complete') ?? false;
    final destination = onboardingDone ? '/home' : '/onboarding/permissions';
    if (mounted) context.go(destination);
  }

  Future<void> _signInWithGoogle() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      final result = await AuthService.instance.signInWithGoogle();
      if (result != null) await _afterAuth();
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = AuthService.errorMessage(e));
    } catch (_) {
      setState(() => _errorMessage = 'Google sign-in was cancelled.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Please enter your email and password.');
      return;
    }

    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      if (_mode == _AuthMode.signIn) {
        await AuthService.instance.signInWithEmail(email, password);
      } else {
        await AuthService.instance.createAccountWithEmail(email, password);
      }
      await _afterAuth();
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = AuthService.errorMessage(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _errorMessage = 'Enter your email above first.');
      return;
    }
    try {
      await AuthService.instance.sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.surface,
            content: Text('Reset link sent to $email',
                style: AppTextStyles.bodyMedium),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = AuthService.errorMessage(e));
    }
  }

  Future<void> _continueAnonymously() async {
    setState(() { _isLoading = true; _errorMessage = null; });
    try {
      await AuthService.instance.signInAnonymously();
      await _afterAuth();
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = AuthService.errorMessage(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 48),

              Text(
                _mode == _AuthMode.signIn ? 'Welcome back' : 'Create account',
                style: AppTextStyles.headingLarge,
              ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.12, end: 0, duration: 250.ms),

              const SizedBox(height: 32),

              // Google button
              AppButton(
                label: 'Continue with Google',
                fullWidth: true,
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _signInWithGoogle,
                leading: Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: const Text('G',
                      style: TextStyle(
                        color: Color(0xFF4285F4),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      )),
                ),
              ).animate().fadeIn(delay: 100.ms, duration: 250.ms),

              const SizedBox(height: 24),

              // Divider
              Row(children: [
                const Expanded(child: Divider(color: AppColors.border)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('or', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textMuted)),
                ),
                const Expanded(child: Divider(color: AppColors.border)),
              ]).animate().fadeIn(delay: 180.ms, duration: 250.ms),

              const SizedBox(height: 24),

              // Email
              AppTextField(
                label: 'Email',
                hint: 'you@example.com',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
              ).animate().fadeIn(delay: 220.ms, duration: 250.ms),

              const SizedBox(height: 16),

              // Password
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Password',
                      style: AppTextStyles.labelMedium
                          .copyWith(color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    style: AppTextStyles.bodyLarge,
                    onFieldSubmitted: (_) => _submitEmail(),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      suffixIcon: GestureDetector(
                        onTap: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                        child: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ).animate().fadeIn(delay: 280.ms, duration: 250.ms),

              // Error message
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(_errorMessage!,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.error)),
              ],

              const SizedBox(height: 8),

              // Forgot password (sign-in mode only)
              if (_mode == _AuthMode.signIn)
                Align(
                  alignment: Alignment.centerRight,
                  child: AppButton.ghost(
                    label: 'Forgot password?',
                    onPressed: _forgotPassword,
                  ),
                ),

              const SizedBox(height: 16),

              // Primary action button
              AppButton(
                label: _mode == _AuthMode.signIn ? 'Sign in' : 'Create account',
                fullWidth: true,
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _submitEmail,
              ).animate().fadeIn(delay: 340.ms, duration: 250.ms),

              const SizedBox(height: 16),

              // Toggle sign-in / sign-up
              Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _mode = _mode == _AuthMode.signIn
                        ? _AuthMode.signUp
                        : _AuthMode.signIn;
                    _errorMessage = null;
                  }),
                  child: Text(
                    _mode == _AuthMode.signIn
                        ? "Don't have an account? Sign up"
                        : 'Already have an account? Sign in',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Continue without account
              Center(
                child: AppButton.ghost(
                  label: 'Continue without account',
                  onPressed: _isLoading ? null : _continueAnonymously,
                ),
              ).animate().fadeIn(delay: 420.ms, duration: 250.ms),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
