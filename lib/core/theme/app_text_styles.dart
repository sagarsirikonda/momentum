import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextStyle get _base => GoogleFonts.spectral(
        color: AppColors.textPrimary,
        height: 1.5,
      );

  // Display
  static TextStyle get displayLarge => _base.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
      );

  static TextStyle get displayMedium => _base.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      );

  // Headings
  static TextStyle get headingLarge => _base.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get headingMedium => _base.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get headingSmall => _base.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w500,
      );

  // Body
  static TextStyle get bodyLarge => _base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodyMedium => _base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodySmall => _base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
      );

  // Labels
  static TextStyle get labelLarge => _base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      );

  static TextStyle get labelMedium => _base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
      );

  static TextStyle get labelSmall => _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: AppColors.textSecondary,
      );

  // Special
  static TextStyle get appTitle => _base.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 6,
      );

  static TextStyle get numericLarge => _base.copyWith(
        fontSize: 56,
        fontWeight: FontWeight.w600,
        letterSpacing: -1,
      );

  static TextStyle get numericMedium => _base.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get caption => _base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: AppColors.textMuted,
        height: 1.4,
      );
}
