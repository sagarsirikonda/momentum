import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Bottom navigation: Today, Calendar, [ + ], Record, Settings.
///
/// Slots 0–4; slot 2 is the raised "+" (opens [showAddSheet]). Used by the
/// tab shell and by the few pushed screens that show the bar.
class MomentumNavBar extends StatelessWidget {
  final int activeSlot;
  final ValueChanged<int> onTap;

  const MomentumNavBar({
    super.key,
    required this.activeSlot,
    required this.onTap,
  });

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Today'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Calendar'),
    null, // "+"
    (Icons.bar_chart_rounded, Icons.bar_chart_rounded, 'Record'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.navBar,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
        border: const Border(
          top: BorderSide(color: AppColors.border),
          left: BorderSide(color: AppColors.border),
          right: BorderSide(color: AppColors.border),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _items[i] == null
                      ? _AddButton(onTap: () => onTap(2))
                      : _NavItem(
                          icon: activeSlot == i ? _items[i]!.$2 : _items[i]!.$1,
                          label: _items[i]!.$3,
                          active: activeSlot == i,
                          onTap: () => onTap(i),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.accentText : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: color,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The raised blue "+": sits above the bar, ringed in the page colour.
class _AddButton extends StatelessWidget {
  final VoidCallback onTap;

  const _AddButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return OverflowBox(
      maxHeight: 120,
      child: Transform.translate(
        offset: const Offset(0, -18),
        child: Semantics(
          button: true,
          label: 'Add',
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                gradient: AppGradients.fab,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.background, width: 5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.32),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(Icons.add_rounded,
                  color: AppColors.onAccent, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Add a task / Add a routine" sheet opened by the "+".
void showAddSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    builder: (_) => const _AddSheet(),
  );
}

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textDisabled,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Add', style: AppTextStyles.headingMedium),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadii.cardLarge),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _SheetOption(
                    icon: Icons.check_box_outlined,
                    title: 'Add task',
                    subtitle: 'Something to get done',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/tasks/create');
                    },
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _SheetOption(
                    icon: Icons.layers_outlined,
                    title: 'Add routine',
                    subtitle: 'A recurring part of your day',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/routines/create');
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SheetOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.cardLarge),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.accentWash,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Icon(icon, size: 20, color: AppColors.accentSoftText),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTextStyles.bodyLarge
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
