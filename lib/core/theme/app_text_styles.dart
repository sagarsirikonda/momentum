import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Type scale: Manrope for titles and numbers, DM Sans for everything else.
///
/// The style names are unchanged from the Spectral era, so every screen picks
/// up the new fonts without edits.
class AppTextStyles {
  AppTextStyles._();

  static TextStyle get _heading => GoogleFonts.manrope(
        color: AppColors.textPrimary,
        height: 1.2,
      );

  static TextStyle get _body => GoogleFonts.dmSans(
        color: AppColors.textPrimary,
        height: 1.4,
      );

  // ── Display & headings (Manrope) ──────────────────────────────────────────
  static TextStyle get displayLarge => _heading.copyWith(
        fontSize: 36,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
        height: 1.15,
      );

  static TextStyle get displayMedium => _heading.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.15,
      );

  /// Screen titles ("Today", "Record").
  static TextStyle get headingLarge => _heading.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
      );

  /// Section titles ("Tasks", "Routines").
  static TextStyle get headingMedium => _heading.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      );

  /// Card titles.
  static TextStyle get headingSmall => _heading.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      );

  // ── Body (DM Sans) ────────────────────────────────────────────────────────
  static TextStyle get bodyLarge => _body.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodyMedium => _body.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodySmall => _body.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
      );

  // ── Labels (DM Sans) ──────────────────────────────────────────────────────
  static TextStyle get labelLarge => _body.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      );

  static TextStyle get labelMedium => _body.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      );

  static TextStyle get labelSmall => _body.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: AppColors.textSecondary,
      );

  // ── Special ───────────────────────────────────────────────────────────────
  /// The "M O M E N T U M" wordmark (splash, onboarding, About). Deliberately
  /// kept in the original Spectral serif with wide tracking: it's the brand
  /// mark, not UI text, so it doesn't follow the Manrope/DM Sans scale.
  static TextStyle get appTitle => GoogleFonts.spectral(
        color: AppColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 6,
        height: 1.5,
      );

  static TextStyle get numericLarge => _heading.copyWith(
        fontSize: 56,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.5,
        height: 1,
      );

  static TextStyle get numericMedium => _heading.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.1,
      );

  static TextStyle get caption => _body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.textMuted,
        height: 1.4,
      );
}
