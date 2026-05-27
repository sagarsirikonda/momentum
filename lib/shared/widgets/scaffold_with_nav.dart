import 'package:flutter/material.dart';
import 'app_bottom_nav.dart';

class ScaffoldWithNav extends StatelessWidget {
  final Widget child;
  final String? title;
  final List<Widget>? actions;
  final bool showNav;
  final PreferredSizeWidget? appBar;

  const ScaffoldWithNav({
    super.key,
    required this.child,
    this.title,
    this.actions,
    this.showNav = true,
    this.appBar,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      body: child,
      bottomNavigationBar: showNav ? const AppBottomNav() : null,
    );
  }
}
