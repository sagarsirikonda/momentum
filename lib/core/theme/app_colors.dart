import 'package:flutter/material.dart';

/// Momentum's palette: graphite surfaces, electric blue identity colour,
/// soft violet as the secondary accent (used for recovery and Pro).
///
/// Every screen reads colours from here, so the look changes in one place.
class AppColors {
  AppColors._();

  // ── Surfaces (darkest → lightest) ─────────────────────────────────────────
  static const Color background = Color(0xFF17161F); // page
  static const Color surface = Color(0xFF211F2A); // grouped lists, inputs
  static const Color surfaceCard = Color(0xFF24222E); // raised cards
  static const Color surfaceElevated = Color(0xFF2C2937); // sheets, chips
  static const Color surfacePressed = Color(0xFF343042); // selected / pressed
  static const Color navBar = Color(0xFF221F2B); // bottom navigation

  // ── Text ──────────────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFFF0EEF5);
  static const Color textSecondary = Color(0xFFAAA6B8);
  static const Color textMuted = Color(0xFF8E8A9E); // still ≥4.5:1 on background
  static const Color textDisabled = Color(0xFF6E6A7E);

  // ── Accent: electric blue ─────────────────────────────────────────────────
  static const Color accent = Color(0xFF568BFF); // fills, active states
  static const Color accentLight = Color(0xFF78A2FF); // gradient top, icons
  static const Color accentText = Color(0xFF8DB1FF); // blue text / links on dark
  static const Color accentSoftText = Color(0xFFA9C3FF); // text on blue wash
  static const Color accentDim = Color(0xFF3D5FB8); // deep blue (gradients)
  static const Color accentWash = Color(0x29568BFF); // 16% blue tint
  static const Color accentBorder = Color(0x40568BFF); // 25% blue outline
  static const Color onAccent = Color(0xFF10182A); // text/icons on blue fills

  // ── Secondary accent: soft violet ─────────────────────────────────────────
  static const Color violet = Color(0xFFB5A0FF);
  static const Color violetText = Color(0xFFC9B8FF);
  static const Color violetWash = Color(0x24B5A0FF); // 14% violet tint
  static const Color violetBorder = Color(0xFF8E7FCC); // recovery checkboxes

  // ── Lines ─────────────────────────────────────────────────────────────────
  static const Color border = Color(0x1FDCD8EE); // 12% card outline
  static const Color borderSubtle = Color(0x14DCD8EE); // 8% dividers
  static const Color checkboxBorder = Color(0xFF6E6A7E);
  static const Color track = Color(0xFF3B3848); // progress tracks

  // ── Status ────────────────────────────────────────────────────────────────
  static const Color success = Color(0xFF9BCB7E);
  static const Color warning = Color(0xFFE9BE79);
  static const Color warningWash = Color(0x1FE9BE79);
  static const Color error = Color(0xFFF08E91);
  static const Color streak = Color(0xFFF0A060); // the streak flame

  // ── Overlays ──────────────────────────────────────────────────────────────
  static const Color overlay = Color(0xC717161F);
  static const Color scrim = Color(0xA3000000);

  // ── Routine colours ───────────────────────────────────────────────────────
  /// Pastel identity colours for routines on the day track, handed out in the
  /// order routines were created.
  static const List<Color> routinePalette = [
    Color(0xFF8FB3FF), // periwinkle
    Color(0xFFFFB98A), // peach
    Color(0xFF8FE3B4), // mint
    Color(0xFFC3A8FF), // lavender
    Color(0xFFF5D77A), // butter
    Color(0xFFFF9EC7), // pink
    Color(0xFF7FDDEB), // aqua
  ];

  static Color routineColor(int index) =>
      routinePalette[index % routinePalette.length];
}

/// The few gradients that carry emphasis. Everything else is a solid surface.
class AppGradients {
  AppGradients._();

  /// Primary buttons, active pill tabs, done checkboxes, "Add".
  static const LinearGradient primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.accentLight, AppColors.accent],
  );

  /// The raised "+" in the bottom bar.
  static const LinearGradient fab = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF83AAFF), Color(0xFF4F83F5)],
  );

  /// Raised cards: a faint light from the top-left.
  static const LinearGradient card = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2D2B37), Color(0xFF25232F)],
  );

  /// Progress fills.
  static const LinearGradient progress = LinearGradient(
    colors: [AppColors.accent, Color(0xFF9DB8FF)],
  );

  /// The day-score gauge arc.
  static const SweepGradient gauge = SweepGradient(
    colors: [AppColors.violet, AppColors.accent],
  );
}

/// Corner radii, so shapes stay consistent across screens.
class AppRadii {
  AppRadii._();

  static const double chip = 8;
  static const double control = 12; // buttons, inputs, small cards
  static const double field = 14;
  static const double card = 16;
  static const double cardLarge = 20;
  static const double sheet = 24;
  static const double pill = 999;
}
