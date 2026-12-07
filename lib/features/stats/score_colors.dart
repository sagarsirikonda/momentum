import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Shades for a day's score, shared by the calendar and the year heatmap so
/// both read the same: no log → dark, then four steps of the accent.
Color scoreHeatColor(int? score) {
  if (score == null) return AppColors.surfaceElevated;
  if (score >= 75) return AppColors.accent;
  if (score >= 50) return AppColors.accent.withValues(alpha: 0.7);
  if (score >= 25) return AppColors.accent.withValues(alpha: 0.45);
  return AppColors.accent.withValues(alpha: 0.25);
}

/// Readable text on top of [scoreHeatColor].
Color scoreHeatTextColor(int? score) =>
    score != null && score >= 75 ? AppColors.background : AppColors.textPrimary;

/// "Less → More" legend swatches, in order.
final List<Color> scoreHeatLegend = [
  scoreHeatColor(null),
  scoreHeatColor(0),
  scoreHeatColor(25),
  scoreHeatColor(50),
  scoreHeatColor(75),
];

/// Small "Less ■■■■■ More" row.
class ScoreHeatLegend extends StatelessWidget {
  final TextStyle style;

  const ScoreHeatLegend({super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Less ', style: style),
        for (final c in scoreHeatLegend)
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        Text(' More', style: style),
      ],
    );
  }
}
