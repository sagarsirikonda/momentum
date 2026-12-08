import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../core/providers/app_providers.dart';

class AccountDeletionScreen extends ConsumerWidget {
  const AccountDeletionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Delete data'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Warning banner
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppColors.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'These actions cannot be undone.',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.error),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Activity data card
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Activity data', style: AppTextStyles.labelLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Deletes tasks, routines, recovery history, scores, and streaks.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Delete activity data',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _showConfirmation(
                        context,
                        ref,
                        title: 'Delete activity data',
                        deleteAccount: false,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Account card
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Account', style: AppTextStyles.headingSmall),
                    const SizedBox(height: 6),
                    Text(
                      'Deletes your account and all associated data permanently.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Delete account',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _showConfirmation(
                        context,
                        ref,
                        title: 'Delete account',
                        deleteAccount: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showConfirmation(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required bool deleteAccount,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
        side: BorderSide(color: AppColors.border),
      ),
      builder: (_) => _ConfirmationSheet(
        title: title,
        onConfirmed: () async {
          final uid = FirebaseAuth.instance.currentUser?.uid;
          final prefs = ref.read(sharedPreferencesProvider);

          // Clear local Hive data first
          await HiveService.instance.clearAll();

          // Delete all Firestore data
          if (uid != null) {
            await FirestoreService.instance.deleteAllUserData(uid);
          }

          if (deleteAccount) {
            // Delete Firebase Auth account
            try {
              await FirebaseAuth.instance.currentUser?.delete();
            } on FirebaseAuthException {
              // requires-recent-login — sign out instead
              await AuthService.instance.signOut();
            }
            await prefs.clear();
            ref.read(onboardingCompleteProvider.notifier).state = false;
            if (context.mounted) context.go('/onboarding/philosophy');
          } else {
            // Reload providers from now-empty Hive
            ref.invalidate(tasksProvider);
            ref.invalidate(routinesProvider);
            ref.invalidate(streakProvider);
            ref.invalidate(userSettingsProvider);
            ref.invalidate(dailyLogsProvider);
            ref.invalidate(recoveryTasksProvider);
            // Stamp the current time so the reset doesn't re-run on empty data
            await prefs.setInt(
                'last_reset_ms', DateTime.now().millisecondsSinceEpoch);
            if (context.mounted) context.go('/data-cleared');
          }
        },
      ),
    );
  }
}

class _ConfirmationSheet extends StatefulWidget {
  final String title;
  final Future<void> Function() onConfirmed;

  const _ConfirmationSheet({
    required this.title,
    required this.onConfirmed,
  });

  @override
  State<_ConfirmationSheet> createState() => _ConfirmationSheetState();
}

class _ConfirmationSheetState extends State<_ConfirmationSheet> {
  final TextEditingController _controller = TextEditingController();
  bool _isLoading = false;

  bool get _canConfirm =>
      _controller.text.trim() == 'DELETE' && !_isLoading;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 36,
              height: 3,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          Text(widget.title, style: AppTextStyles.headingSmall),
          const SizedBox(height: 8),
          Text(
            'This action cannot be undone.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),

          AppTextField(
            controller: _controller,
            hint: 'Type DELETE to confirm',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),

          AppButton(
            label: 'Confirm deletion',
            variant: AppButtonVariant.primary,
            fullWidth: true,
            isLoading: _isLoading,
            onPressed: _canConfirm
                ? () async {
                    setState(() => _isLoading = true);
                    Navigator.of(context).pop();
                    await widget.onConfirmed();
                  }
                : null,
          ),
          const SizedBox(height: 10),
          AppButton.ghost(
            label: 'Cancel',
            fullWidth: true,
            onPressed:
                _isLoading ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
