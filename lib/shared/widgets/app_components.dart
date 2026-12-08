import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

// Small shared building blocks for the Momentum look. Screens compose these
// instead of styling rows, checkboxes and tags themselves.

/// "Tasks  2 left" with an optional action on the right.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? detail;
  final Color? detailColor;
  final Widget? action;

  const SectionHeader({
    super.key,
    required this.title,
    this.detail,
    this.detailColor,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            children: [
              Text(title, style: AppTextStyles.headingMedium),
              if (detail != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    detail!,
                    style: AppTextStyles.bodySmall.copyWith(
                        color: detailColor ?? AppColors.textSecondary),
                  ),
                ),
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

/// Small grey label above a group ("Suggested for today", "Yesterday").
class GroupLabel extends StatelessWidget {
  final String text;
  final Widget? leading;
  final Widget? trailing;

  const GroupLabel(this.text, {super.key, this.leading, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 7)],
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.labelMedium
                .copyWith(color: AppColors.textSecondary),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

enum GroupTone { plain, raised, violet }

/// A rounded group of rows separated by thin dividers.
class GroupCard extends StatelessWidget {
  final List<Widget> children;
  final GroupTone tone;
  final EdgeInsetsGeometry padding;

  const GroupCard({
    super.key,
    required this.children,
    this.tone = GroupTone.plain,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(const Divider(height: 1, color: AppColors.borderSubtle));
      }
      rows.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: tone == GroupTone.raised ? null : AppColors.surface,
        gradient: tone == GroupTone.raised ? AppGradients.card : null,
        borderRadius: BorderRadius.circular(AppRadii.cardLarge),
        border: Border.all(
          color: tone == GroupTone.violet
              ? AppColors.violet.withValues(alpha: 0.22)
              : AppColors.border,
        ),
      ),
      padding: padding,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}

/// Rounded-square checkbox. Blue when done; violet outline for recovery.
class AppCheck extends StatelessWidget {
  final bool checked;
  final bool violet;
  final double size;

  const AppCheck({
    super.key,
    required this.checked,
    this.violet = false,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: checked
            ? (violet
                ? const LinearGradient(
                    colors: [AppColors.violetText, AppColors.violet])
                : AppGradients.primary)
            : null,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: checked
            ? null
            : Border.all(
                color: violet ? AppColors.violetBorder : AppColors.checkboxBorder,
                width: 2,
              ),
      ),
      child: checked
          ? Icon(Icons.check_rounded,
              size: size * 0.66, color: AppColors.onAccent)
          : null,
    );
  }
}

enum TagTone { neutral, accent, violet, warning, success }

/// Small rounded tag ("+2", "Day 2 of 3", "PRO").
class AppTag extends StatelessWidget {
  final String text;
  final TagTone tone;
  final bool pill;

  const AppTag(this.text,
      {super.key, this.tone = TagTone.neutral, this.pill = false});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      TagTone.neutral => (const Color(0x14DCD8EE), AppColors.textSecondary),
      TagTone.accent => (AppColors.accentWash, AppColors.accentSoftText),
      TagTone.violet => (AppColors.violetWash, AppColors.violetText),
      TagTone.warning => (AppColors.warningWash, AppColors.warning),
      TagTone.success =>
        (AppColors.success.withValues(alpha: 0.14), AppColors.success),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius:
            BorderRadius.circular(pill ? AppRadii.pill : AppRadii.chip),
      ),
      child: Text(
        text,
        style: AppTextStyles.labelMedium
            .copyWith(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Rounded progress bar with the blue gradient fill.
class AppProgressBar extends StatelessWidget {
  final double value; // 0..1
  final double height;

  const AppProgressBar({super.key, required this.value, this.height = 7});

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.track,
        borderRadius: BorderRadius.circular(height),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: v,
        child: Container(
          decoration: BoxDecoration(
            gradient: AppGradients.progress,
            borderRadius: BorderRadius.circular(height),
          ),
        ),
      ),
    );
  }
}

/// Day-score gauge: a 270° arc with a violet→blue fill and the number inside.
class ScoreGauge extends StatelessWidget {
  final int score; // 0..100
  final double size;
  final String label;

  const ScoreGauge({
    super.key,
    required this.score,
    this.size = 88,
    this.label = 'score',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GaugePainter(score.clamp(0, 100) / 100),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$score',
                  style: AppTextStyles.numericMedium
                      .copyWith(fontSize: size * 0.28, height: 1)),
              const SizedBox(height: 2),
              Text(label,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double fraction;

  _GaugePainter(this.fraction);

  static const _start = math.pi * 0.75; // bottom-left
  static const _sweep = math.pi * 1.5; // 270°

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.085;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - stroke / 2,
    );
    final track = Paint()
      ..color = AppColors.track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, track);
    if (fraction <= 0) return;
    final fill = Paint()
      // Rotate the gradient to start where the arc starts, so it never
      // wraps past 360° (which would recolour the end of a high score).
      ..shader = const SweepGradient(
        endAngle: _sweep,
        colors: [AppColors.violet, AppColors.accent],
        tileMode: TileMode.clamp,
        transform: GradientRotation(_start),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep * fraction, false, fill);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.fraction != fraction;
}
