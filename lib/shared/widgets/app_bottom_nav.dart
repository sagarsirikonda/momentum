import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/providers/app_providers.dart';

class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({super.key});

  static const _routes = [
    '/home',
    '/calendar',
    '/record',
    '/account',
  ];

  void _onTap(BuildContext context, WidgetRef ref, int index) {
    if (index == 2) {
      // FAB center — handled separately
      _showAddSheet(context);
      return;
    }
    final routeIndex = index > 2 ? index - 1 : index;
    ref.read(activeTabProvider.notifier).state = index;
    context.go(_routes[routeIndex]);
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: AppColors.border),
      ),
      builder: (_) => const _AddSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeIndex = ref.watch(activeTabProvider);

    return Container(
      height: 68,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          _NavItem(
            icon: Icons.check_rounded,
            isActive: activeIndex == 0,
            onTap: () => _onTap(context, ref, 0),
          ),
          _NavItem(
            icon: Icons.calendar_month_outlined,
            isActive: activeIndex == 1,
            onTap: () => _onTap(context, ref, 1),
          ),
          // Central FAB
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: () => _showAddSheet(context),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.add_rounded,
                      color: AppColors.background, size: 26),
                ),
              ),
            ),
          ),
          _NavItem(
            icon: Icons.bar_chart_rounded,
            isActive: activeIndex == 3,
            onTap: () => _onTap(context, ref, 3),
          ),
          _NavItem(
            icon: Icons.person_outline_rounded,
            isActive: activeIndex == 4,
            onTap: () => _onTap(context, ref, 4),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: isActive ? 0.9 : 0.35,
          child: Icon(icon, color: AppColors.textPrimary, size: 24),
        ),
      ),
    );
  }
}

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            _SheetOption(
              title: 'Add task',
              subtitle: 'Create a one-time task to complete',
              onTap: () {
                Navigator.pop(context);
                context.push('/tasks/create');
              },
            ),
            const SizedBox(height: 1),
            _SheetOption(
              title: 'Add routine',
              subtitle: 'Set up a recurring structure for your day',
              onTap: () {
                Navigator.pop(context);
                context.push('/routines/create');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SheetOption({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
