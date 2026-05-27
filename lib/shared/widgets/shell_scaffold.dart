import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

class ShellScaffold extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const ShellScaffold({super.key, required this.navigationShell});

  @override
  State<ShellScaffold> createState() => _ShellScaffoldState();
}

class _ShellScaffoldState extends State<ShellScaffold> {
  DateTime? _lastBackPress;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPress == null ||
            now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: widget.navigationShell,
        bottomNavigationBar:
            _ShellNav(navigationShell: widget.navigationShell),
      ),
    );
  }
}

// ── Crossfade container used by StatefulShellRoute ────────────────────────────
//
// Keeps ALL branch navigators alive in a Stack at all times (so scroll
// positions and state are preserved when switching tabs) and fades each
// branch in/out with AnimatedOpacity — a true crossfade, no black flash.

class TabFadeContainer extends StatefulWidget {
  final StatefulNavigationShell navigationShell;
  final List<Widget> children;

  const TabFadeContainer({
    super.key,
    required this.navigationShell,
    required this.children,
  });

  @override
  State<TabFadeContainer> createState() => _TabFadeContainerState();
}

class _TabFadeContainerState extends State<TabFadeContainer> {
  @override
  Widget build(BuildContext context) {
    final current = widget.navigationShell.currentIndex;
    return Stack(
      fit: StackFit.expand,
      children: widget.children.asMap().entries.map((entry) {
        final isActive = entry.key == current;
        return AnimatedOpacity(
          opacity: isActive ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          child: IgnorePointer(
            ignoring: !isActive,
            child: entry.value,
          ),
        );
      }).toList(),
    );
  }
}

// ── Persistent bottom nav ─────────────────────────────────────────────────────

class _ShellNav extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _ShellNav({required this.navigationShell});

  // branch 0-3 → nav slot 0,1,_,3,4 (slot 2 is the FAB, not a branch)
  int get _activeNavSlot {
    final b = navigationShell.currentIndex;
    return b >= 2 ? b + 1 : b;
  }

  void _onTap(BuildContext context, int navSlot) {
    if (navSlot == 2) {
      _showAddSheet(context);
      return;
    }
    final branchIndex = navSlot > 2 ? navSlot - 1 : navSlot;
    navigationShell.goBranch(
      branchIndex,
      // Tap active tab → pop to branch root (same as iOS tab bar behaviour)
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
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
  Widget build(BuildContext context) {
    final active = _activeNavSlot;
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
            isActive: active == 0,
            onTap: () => _onTap(context, 0),
          ),
          _NavItem(
            icon: Icons.calendar_month_outlined,
            isActive: active == 1,
            onTap: () => _onTap(context, 1),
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
            isActive: active == 3,
            onTap: () => _onTap(context, 3),
          ),
          _NavItem(
            icon: Icons.settings_outlined,
            isActive: active == 4,
            onTap: () => _onTap(context, 4),
          ),
        ],
      ),
    );
  }
}

// ── Nav item ──────────────────────────────────────────────────────────────────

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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.expand(
          child: Center(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isActive ? 0.9 : 0.35,
              child: Icon(icon, color: AppColors.textPrimary, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Add sheet ─────────────────────────────────────────────────────────────────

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
              style: AppTextStyles.labelLarge,
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
