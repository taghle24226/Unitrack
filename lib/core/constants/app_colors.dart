import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // === Couleurs principales (identiques light/dark) ===
  static const Color primary = Color(0xFF4F6EF7);
  static const Color primaryLight = Color(0xFFEBEEFE);
  static const Color primaryDark = Color(0xFF2E4ED4);

  static const Color secondary = Color(0xFF7C5CBF);
  static const Color secondaryLight = Color(0xFFF0EBFB);

  static const Color accent = Color(0xFFFF6B6B);
  static const Color accentLight = Color(0xFFFFEEEE);

  static const Color teal = Color(0xFF00BFA5);
  static const Color tealLight = Color(0xFFE0F7F4);

  static const Color amber = Color(0xFFFFB300);
  static const Color amberLight = Color(0xFFFFF8E1);

  static const Color success = Color(0xFF00C07F);
  static const Color successLight = Color(0xFFE0FAF1);

  static const Color purple = Color(0xFF7C5CBF);
  static const Color purpleLight = Color(0xFFF0EBFB);

  static const Color warning = Color(0xFFFFB300);
  static const Color warningLight = Color(0xFFFFF8E1);

  static const Color danger = Color(0xFFFF4757);
  static const Color dangerLight = Color(0xFFFFECEE);

  static const Color coral = Color(0xFFFF6B6B);
  static const Color coralLight = Color(0xFFFFEEEE);

  /// Variantes foncées, lisibles avec du texte blanc ou sur fond clair.
  static const Color successFonce = Color(0xFF007A52);
  static const Color dangerFonce = Color(0xFFC62838);

  // === Couleurs LIGHT (valeurs par défaut pour const) ===
  static const Color background = Color(0xFFF5F6FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF0F2FF);
  static const Color border = Color(0xFFE8EAED);
  static const Color textPrimary = Color(0xFF1A1D2E);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textHint = Color(0xFF6F7785);

  // === Couleurs DARK ===
  static const Color backgroundDark = Color(0xFF12121C);
  static const Color surfaceDark = Color(0xFF1E1E2E);
  static const Color surfaceVariantDark = Color(0xFF252538);
  static const Color borderDark = Color(0xFF2E2E42);
  static const Color textPrimaryDark = Color(0xFFF0F0FF);
  static const Color textSecondaryDark = Color(0xFF9090A8);
  static const Color textHintDark = Color(0xFF8585A0);

  // === Gradients ===
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF4F6EF7), Color(0xFF7C5CBF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient successGradient = LinearGradient(
    colors: [Color(0xFF00C07F), Color(0xFF00BFA5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGradient = LinearGradient(
    colors: [Color(0xFFFF6B6B), Color(0xFFFF8E53)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient amberGradient = LinearGradient(
    colors: [Color(0xFFFFB300), Color(0xFFFF8F00)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // === Couleurs par module ===
  static const List<Color> moduleColors = [
    Color(0xFF4F6EF7),
    Color(0xFF00C07F),
    Color(0xFFFF6B6B),
    Color(0xFF7C5CBF),
    Color(0xFFFFB300),
    Color(0xFF00BFA5),
    Color(0xFFFF4757),
    Color(0xFF26de81),
  ];

  static Color noteColor(double note) {
    if (note >= 14) return success;
    if (note >= 10) return warning;
    return danger;
  }
}

/// Extension sur BuildContext pour obtenir les couleurs adaptées au thème actif
extension ThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get bgColor => isDark ? AppColors.backgroundDark : AppColors.background;
  Color get surfaceColor => isDark ? AppColors.surfaceDark : AppColors.surface;
  Color get surfaceVariantColor =>
      isDark ? AppColors.surfaceVariantDark : AppColors.surfaceVariant;
  Color get borderColor => isDark ? AppColors.borderDark : AppColors.border;
  Color get textPrimaryColor =>
      isDark ? AppColors.textPrimaryDark : AppColors.textPrimary;
  Color get textSecondaryColor =>
      isDark ? AppColors.textSecondaryDark : AppColors.textSecondary;
  Color get textHintColor =>
      isDark ? AppColors.textHintDark : AppColors.textHint;

  /// Version de [couleur] lisible comme texte sur le fond actif.
  Color encre(Color couleur) {
    final hsl = HSLColor.fromColor(couleur);
    return hsl
        .withLightness(isDark
            ? hsl.lightness.clamp(0.68, 1.0)
            : hsl.lightness.clamp(0.0, 0.32))
        .toColor();
  }
}

/// Couleur stable associée à un identifiant (matière, module…).
Color couleurPour(String cle) => AppColors.moduleColors[
    cle.codeUnits.fold(0, (s, c) => (s * 31 + c) & 0x7fffffff) %
        AppColors.moduleColors.length];

LinearGradient degrade(Color couleur) {
  final hsl = HSLColor.fromColor(couleur);
  return LinearGradient(
    colors: [
      couleur,
      hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor(),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
