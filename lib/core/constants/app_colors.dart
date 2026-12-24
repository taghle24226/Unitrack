import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // === Accents des espaces, lisibles avec du texte blanc ===
  static const Color indigo = Color(0xFF4F5BD5);
  static const Color sarcelle = Color(0xFF0E7C74);
  static const Color violet = Color(0xFF7A4FC7);
  static const Color ardoise = Color(0xFF2B3A55);

  // === Couleurs principales (identiques light/dark) ===
  static const Color primary = indigo;
  static const Color primaryLight = Color(0xFFE9EBFB);

  static const Color secondary = violet;
  static const Color accent = Color(0xFFEF6C5B);
  static const Color teal = Color(0xFF14A098);
  static const Color purple = violet;

  // === Alertes : distinctes des accents, toujours doublées d'une icône ===
  static const Color success = Color(0xFF12A673);
  static const Color warning = Color(0xFFE09B12);
  static const Color amber = warning;
  static const Color danger = Color(0xFFE5484D);

  /// Variantes foncées, lisibles avec du texte blanc ou sur fond clair.
  static const Color successFonce = Color(0xFF0B7550);
  static const Color dangerFonce = Color(0xFFBF2F39);

  // === Clair : bleu brume et encre ===
  static const Color background = Color(0xFFF4F7FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFEAEFF8);
  static const Color border = Color(0xFFDDE4F0);
  static const Color textPrimary = Color(0xFF14213D);
  static const Color textSecondary = Color(0xFF55607A);
  static const Color textHint = Color(0xFF65708A);

  // === Sombre : nuit ===
  static const Color backgroundDark = Color(0xFF0B1220);
  static const Color surfaceDark = Color(0xFF141D2F);
  static const Color surfaceVariantDark = Color(0xFF1D2840);
  static const Color borderDark = Color(0xFF2A3753);
  static const Color textPrimaryDark = Color(0xFFEAF0FB);
  static const Color textSecondaryDark = Color(0xFFA5B1C9);
  static const Color textHintDark = Color(0xFF8E9BB6);

  // === Dégradés, assez foncés pour du texte blanc ===
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF4F5BD5), Color(0xFF6B4FC9)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient tealGradient = LinearGradient(
    colors: [Color(0xFF0E7C74), Color(0xFF1A6A86)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient violetGradient = LinearGradient(
    colors: [Color(0xFF7A4FC7), Color(0xFF5B4FCB)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient ardoiseGradient = LinearGradient(
    colors: [Color(0xFF2B3A55), Color(0xFF3D4F73)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient successGradient = LinearGradient(
    colors: [Color(0xFF0B7550), Color(0xFF0E7C74)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient accentGradient = LinearGradient(
    colors: [Color(0xFFC2473A), Color(0xFFB0552B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient amberGradient = LinearGradient(
    colors: [Color(0xFF9A6400), Color(0xFF8A5200)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // === Couleurs par module ===
  static const List<Color> moduleColors = [
    Color(0xFF4F5BD5),
    Color(0xFF12A673),
    Color(0xFFEF6C5B),
    Color(0xFF8A5FD6),
    Color(0xFFE09B12),
    Color(0xFF14A098),
    Color(0xFFE5488A),
    Color(0xFF3C8BD9),
  ];

  /// Couleur de performance. Elle ne dit rien de la décision officielle.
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

  /// Accent de l'espace connecté, lisible comme texte ou icône.
  Color get accent => Theme.of(this).colorScheme.primary;

  /// Accent plein, à utiliser sous du texte blanc.
  Color get accentFond => accentRole.fond;
  LinearGradient get accentDegrade => accentRole.degrade;
  AccentRole get accentRole =>
      Theme.of(this).extension<AccentRole>() ?? AccentRole.indigo;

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

/// Identité d'un espace : indigo étudiant, sarcelle enseignant, violet
/// scolarité, ardoise pour la console du propriétaire.
class AccentRole extends ThemeExtension<AccentRole> {
  final Color fond;

  /// Accent éclairci pour le thème sombre.
  final Color clair;
  final LinearGradient degrade;
  const AccentRole._(this.fond, this.clair, this.degrade);

  static const indigo = AccentRole._(
      AppColors.indigo, Color(0xFFA3ACFF), AppColors.primaryGradient);
  static const sarcelle = AccentRole._(
      AppColors.sarcelle, Color(0xFF5FD4C9), AppColors.tealGradient);
  static const violet = AccentRole._(
      AppColors.violet, Color(0xFFC4A6FF), AppColors.violetGradient);
  static const ardoise = AccentRole._(
      AppColors.ardoise, Color(0xFFB4C4E4), AppColors.ardoiseGradient);

  @override
  AccentRole copyWith() => this;

  @override
  AccentRole lerp(AccentRole? other, double t) =>
      t < 0.5 || other == null ? this : other;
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
