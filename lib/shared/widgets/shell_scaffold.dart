import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import 'momentum_nav_bar.dart';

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

  // branch 0-3 → nav slot 0,1,_,3,4 (slot 2 is the "+", not a branch)
  int get _activeNavSlot {
    final b = navigationShell.currentIndex;
    return b >= 2 ? b + 1 : b;
  }

  void _onTap(BuildContext context, int navSlot) {
    if (navSlot == 2) {
      showAddSheet(context);
      return;
    }
    final branchIndex = navSlot > 2 ? navSlot - 1 : navSlot;
    navigationShell.goBranch(
      branchIndex,
      // Tap active tab → pop to branch root (same as iOS tab bar behaviour)
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MomentumNavBar(
      activeSlot: _activeNavSlot,
      onTap: (slot) => _onTap(context, slot),
    );
  }
}
