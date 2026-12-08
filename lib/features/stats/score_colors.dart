import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Shades for a day's score, shared by the calendar and the year heatmap so
/// both read the same: no log → dark, then four steps of the accent.
Color scoreHeatColor(int? score) {
  if (score == null) return const Color(0xFF2E2B3A);
  if (score >= 75) return AppColors.accent;
  if (score >= 50) return const Color(0xFF4A6CD0);
  if (score >= 25) return const Color(0xFF3A4F8E);
  return const Color(0xFF2F3A5E);
}

/// Readable text on top of [scoreHeatColor].
Color scoreHeatTextColor(int? score) =>
    score != null && score >= 75 ? AppColors.onAccent : AppColors.textPrimary;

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
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        Text(' More', style: style),
      ],
    );
  }
}
