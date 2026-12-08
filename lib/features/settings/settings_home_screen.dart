import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/hive_service.dart';
import '../../core/services/sync_service.dart';
import '../../shared/widgets/scaffold_with_nav.dart';

class SettingsHomeScreen extends ConsumerStatefulWidget {
  const SettingsHomeScreen({super.key});

  @override
  ConsumerState<SettingsHomeScreen> createState() =>
      _SettingsHomeScreenState();
}

class _SettingsHomeScreenState extends ConsumerState<SettingsHomeScreen> {
  bool _syncing = false;

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text('Sign out', style: AppTextStyles.headingSmall),
        content: Text(
          'You will need to sign in again to access your data.',
          style:
              AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(false),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context, rootNavigator: true).pop(true),
            child: Text('Sign out',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.accent)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await HiveService.instance.clearAll();
        await AuthService.instance.signOut();
        final prefs = ref.read(sharedPreferencesProvider);
        await prefs.setBool('is_logged_in', false);
        ref.read(isLoggedInProvider.notifier).state = false;
        ref.invalidate(tasksProvider);
        ref.invalidate(routinesProvider);
        ref.invalidate(streakProvider);
        ref.invalidate(userSettingsProvider);
        ref.invalidate(dailyLogsProvider);
        ref.invalidate(recoveryTasksProvider);
      } finally {
        if (mounted) context.go('/onboarding/account');
      }
    }
  }

  Future<void> _syncNow() async {
    final uid = ref.read(currentUserProvider).value?.uid;
    if (uid == null || _syncing) return;
    setState(() => _syncing = true);
    String? errorMessage;
    try {
      if (HiveService.instance.isEmpty) {
        await SyncService.instance.pull(uid);
        _invalidateAll();
      } else {
        await SyncService.instance.push(uid);
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorMessage != null
                  ? 'Sync failed: $errorMessage'
                  : 'Sync complete',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            backgroundColor: errorMessage != null
                ? AppColors.error
                : AppColors.surfaceElevated,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _invalidateAll() {
    ref.invalidate(tasksProvider);
    ref.invalidate(routinesProvider);
    ref.invalidate(streakProvider);
    ref.invalidate(userSettingsProvider);
    ref.invalidate(dailyLogsProvider);
    ref.invalidate(recoveryTasksProvider);
    ref.invalidate(repeatTemplatesProvider);
  }

  String? _lastSyncLabel() {
    final last = HiveService.instance.getLastSyncAt();
    if (last == null) return null;
    return DateFormat('MMM d, h:mm a').format(last);
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldWithNav(
      showNav: false,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Account', style: AppTextStyles.displayMedium),
                  const SizedBox(height: 4),
                  Builder(builder: (_) {
                    final user = ref.watch(currentUserProvider).value;
                    final email = user?.email;
                    final label = email != null
                        ? 'Signed in as $email'
                        : 'Guest account';
                    return Text(
                      label,
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: AppColors.textMuted),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _SettingsItem(
                    label: 'What is MOMENTUM',
                    onTap: () => context.push('/what-is-momentum'),
                  ),
                  _SettingsItem(
                    label: 'How to use MOMENTUM',
                    onTap: () => context.push('/how-to-use'),
                  ),
                  _SettingsItem(
                    label: 'Notification settings',
                    onTap: () => context.push('/settings/notifications'),
                  ),
                  _SettingsItem(
                    label: 'Repeat templates',
                    onTap: () => context.push('/settings/repeat-templates'),
                  ),
                  _SettingsItem(
                    label: 'Pro subscription',
                    onTap: () => context.push('/settings/subscription'),
                  ),
                  _SettingsItem(
                    label: 'Data export',
                    onTap: () => context.push('/settings/export'),
                  ),
                  _SettingsItem(
                    label: 'Delete data or account',
                    onTap: () => context.push('/settings/delete-account'),
                    isDestructive: true,
                  ),
                  _SettingsItem(
                    label: 'Sign out',
                    onTap: _signOut,
                    isDestructive: true,
                  ),
                  const SizedBox(height: 32),
                  const Divider(
                    color: AppColors.border,
                    height: 1,
                    indent: 20,
                    endIndent: 20,
                  ),
                  const SizedBox(height: 16),
                  _AboutItem(
                    label: 'About',
                    onTap: () => context.push('/about'),
                  ),
                  _AboutItem(
                    label: 'Terms & Conditions',
                    onTap: () => context.push('/terms'),
                  ),
                  _AboutItem(
                    label: 'Privacy Policy',
                    onTap: () => context.push('/privacy'),
                  ),
                  const SizedBox(height: 32),
                  // ── Sync ──────────────────────────────────────────────────
                  Center(
                    child: Column(
                      children: [
                        TextButton.icon(
                          onPressed: _syncing ? null : _syncNow,
                          icon: _syncing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.accent,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded,
                                  color: AppColors.accent, size: 18),
                          label: Text(
                            _syncing ? 'Syncing…' : 'Sync now',
                            style: AppTextStyles.labelLarge
                                .copyWith(color: AppColors.accent),
                          ),
                        ),
                        Text(
                          'Backs up your data to the cloud.',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary),
                        ),
                        if (_lastSyncLabel() != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Last sync: ${_lastSyncLabel()}',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Text(
                      '3.0.0',
                      style: AppTextStyles.caption,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  const _SettingsItem({
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodyLarge.copyWith(
                  color: isDestructive
                      ? AppColors.error
                      : AppColors.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: isDestructive
                  ? AppColors.error.withValues(alpha: 0.6)
                  : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutItem extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AboutItem({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
