import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';

enum AppButtonVariant { primary, secondary, ghost, danger }

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool fullWidth;
  final Widget? leading;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.fullWidth = false,
    this.leading,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.fullWidth = false,
    this.leading,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.ghost({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.fullWidth = false,
    this.leading,
  }) : variant = AppButtonVariant.ghost;

  @override
  Widget build(BuildContext context) {
    final bool disabled = onPressed == null || isLoading;

    return AnimatedOpacity(
      duration: AppTheme.fast,
      opacity: disabled ? 0.45 : 1.0,
      child: SizedBox(
        width: fullWidth ? double.infinity : null,
        height: 50,
        child: _buildButton(),
      ),
    );
  }

  Color get _foreground => switch (variant) {
        AppButtonVariant.primary => AppColors.onAccent,
        AppButtonVariant.secondary => AppColors.accentSoftText,
        AppButtonVariant.ghost => AppColors.textSecondary,
        AppButtonVariant.danger => AppColors.error,
      };

  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.field),
  );

  Widget _buildButton() {
    final content = isLoading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: _foreground),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8)],
              // The label takes the variant's foreground colour (labelLarge
              // alone would be light text, unreadable on the blue fill).
              Text(label,
                  style: AppTextStyles.labelLarge.copyWith(
                      color: _foreground, fontWeight: FontWeight.w700)),
            ],
          );

    switch (variant) {
      case AppButtonVariant.primary:
        // Blue gradient fill; the button itself is transparent over it.
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: AppGradients.primary,
            borderRadius: BorderRadius.circular(AppRadii.field),
          ),
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: _foreground,
              shape: _shape,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24),
            ),
            child: content,
          ),
        );
      case AppButtonVariant.secondary:
        return OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.accentWash,
            foregroundColor: _foreground,
            side: const BorderSide(color: AppColors.accentBorder),
            shape: _shape,
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          child: content,
        );
      case AppButtonVariant.ghost:
        return TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: _foreground,
            shape: _shape,
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: content,
        );
      case AppButtonVariant.danger:
        return OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: _foreground,
            side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
            shape: _shape,
            padding: const EdgeInsets.symmetric(horizontal: 24),
          ),
          child: content,
        );
    }
  }
}
