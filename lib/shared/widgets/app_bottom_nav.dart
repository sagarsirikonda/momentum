import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import 'momentum_nav_bar.dart';

/// Bottom bar for pushed screens outside the tab shell (e.g. Routines list).
/// Same look as the shell's bar; taps navigate with `go`.
class AppBottomNav extends ConsumerWidget {
  const AppBottomNav({super.key});

  static const _routes = ['/home', '/calendar', '/record', '/account'];

  void _onTap(BuildContext context, WidgetRef ref, int slot) {
    if (slot == 2) {
      showAddSheet(context);
      return;
    }
    ref.read(activeTabProvider.notifier).state = slot;
    context.go(_routes[slot > 2 ? slot - 1 : slot]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MomentumNavBar(
      activeSlot: ref.watch(activeTabProvider),
      onTap: (slot) => _onTap(context, ref, slot),
    );
  }
}
