import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../widgets/verre.dart';

/// Thème clair ou sombre, décliné par accent d'espace.
///
/// Grille de 8, rayons de 12 (champs), 16 (boutons) et 20 à 24 (cartes,
/// panneaux), zones tactiles de 48.
abstract final class AppTheme {
  static const _secours = ['NotoSansArabic'];
  static const rayonChamp = 14.0;
  static const rayonCarte = 20.0;
  static const rayonPanneau = 24.0;

  /// Un bouton choisit lui-même la couleur de son texte.
  static TextStyle _sansCouleur(TextStyle s) => TextStyle(
      fontFamily: s.fontFamily,
      fontFamilyFallback: _secours,
      fontSize: s.fontSize,
      fontWeight: s.fontWeight);

  static ThemeData theme(Brightness luminosite,
      {AccentRole accent = AccentRole.indigo, bool contraste = false}) {
    final sombre = luminosite == Brightness.dark;
    final primaire = sombre ? accent.clair : accent.fond;
    final surPrimaire = sombre ? AppColors.backgroundDark : Colors.white;
    final fond = sombre ? AppColors.backgroundDark : AppColors.background;
    final surface = sombre ? AppColors.surfaceDark : AppColors.surface;
    final variante =
        sombre ? AppColors.surfaceVariantDark : AppColors.surfaceVariant;
    final texte = sombre ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final second =
        sombre ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final indice = sombre ? AppColors.textHintDark : AppColors.textHint;
    final bord =
        contraste ? second : (sombre ? AppColors.borderDark : AppColors.border);
    final erreur = sombre ? const Color(0xFFFF9A9D) : AppColors.dangerFonce;

    // Les styles des barres et des boutons n'héritent pas de `textTheme` : la
    // police y est reprise, avec celle de l'arabe en secours.
    final police = Typography.material2021(platform: defaultTargetPlatform)
        .black
        .bodyMedium!
        .fontFamily;
    TextStyle style(double taille, FontWeight poids,
            {double espacement = 0, Color? couleur}) =>
        TextStyle(
            fontFamily: police,
            fontFamilyFallback: _secours,
            fontSize: taille,
            fontWeight: poids,
            letterSpacing: espacement,
            color: couleur ?? texte);
    OutlineInputBorder contour(Color couleur, [double largeur = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(rayonChamp),
          borderSide: BorderSide(color: couleur, width: largeur),
        );
    final formeBouton =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));

    return ThemeData(
      useMaterial3: true,
      brightness: luminosite,
      // Évite que le navigateur télécharge une police pour l'arabe.
      fontFamilyFallback: _secours,
      extensions: [accent],
      colorScheme: ColorScheme(
        brightness: luminosite,
        primary: primaire,
        onPrimary: surPrimaire,
        primaryContainer:
            Color.alphaBlend(primaire.withAlpha(sombre ? 50 : 28), surface),
        onPrimaryContainer: texte,
        secondary: sombre ? const Color(0xFFC4A6FF) : AppColors.violet,
        onSecondary: surPrimaire,
        tertiary: AppColors.success,
        onTertiary: Colors.white,
        surface: surface,
        surfaceContainerLowest: surface,
        surfaceContainerLow: surface,
        surfaceContainer: surface,
        surfaceContainerHigh: surface,
        surfaceContainerHighest: variante,
        onSurface: texte,
        onSurfaceVariant: second,
        outline: bord,
        outlineVariant: bord,
        error: erreur,
        onError: sombre ? AppColors.backgroundDark : Colors.white,
      ),
      // Les halos sont peints derrière chaque page, voir FondHalos.
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: fond,
      focusColor: primaire.withAlpha(50),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _TransitionFondue(),
        TargetPlatform.iOS: _TransitionIos(),
        TargetPlatform.macOS: _TransitionFondue(),
        TargetPlatform.windows: _TransitionFondue(),
        TargetPlatform.linux: _TransitionFondue(),
        TargetPlatform.fuchsia: _TransitionFondue(),
      }),
      appBarTheme: AppBarTheme(
        // Fond transparent : Flutter choisirait à tort des icônes blanches.
        systemOverlayStyle:
            sombre ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        backgroundColor: Colors.transparent,
        foregroundColor: texte,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: style(20, FontWeight.w700, espacement: -0.4),
        iconTheme: IconThemeData(color: texte),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: contour(bord),
        enabledBorder: contour(bord),
        focusedBorder: contour(primaire, 2),
        errorBorder: contour(erreur),
        focusedErrorBorder: contour(erreur, 2),
        labelStyle: TextStyle(color: second),
        floatingLabelStyle: TextStyle(color: primaire),
        hintStyle: TextStyle(color: indice),
        prefixIconColor: second,
        suffixIconColor: second,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaire,
          foregroundColor: surPrimaire,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: formeBouton,
          elevation: 0,
          textStyle: _sansCouleur(style(15, FontWeight.w600)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: formeBouton,
          textStyle: _sansCouleur(style(14, FontWeight.w600)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaire,
          side:
              BorderSide(color: contraste ? primaire : primaire.withAlpha(120)),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: formeBouton,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaire,
          textStyle: _sansCouleur(style(14, FontWeight.w600)),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: formeBouton,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent.fond,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rayonCarte),
          side: BorderSide(color: bord),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(rayonPanneau),
          side: BorderSide(color: bord),
        ),
        titleTextStyle: style(19, FontWeight.w700, espacement: -0.3),
        contentTextStyle:
            style(14, FontWeight.w400, couleur: second).copyWith(height: 1.45),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(rayonPanneau)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: bord),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 52,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: style(15, FontWeight.w600),
        subtitleTextStyle: style(13, FontWeight.w400, couleur: second),
        iconColor: second,
      ),
      dividerTheme: DividerThemeData(color: bord, space: 1, thickness: 0.5),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor:
            Color.alphaBlend(primaire.withAlpha(sombre ? 60 : 36), surface),
        side: BorderSide(color: bord),
        labelStyle: style(13, FontWeight.w500),
        checkmarkColor: primaire,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primaire,
        linearTrackColor: variante,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? surPrimaire : second),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? primaire : variante),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? primaire : second),
      ),
      textTheme: TextTheme(
        displayLarge: style(32, FontWeight.w800, espacement: -1),
        displayMedium: style(28, FontWeight.w700, espacement: -0.5),
        displaySmall: style(24, FontWeight.w700, espacement: -0.5),
        headlineMedium: style(20, FontWeight.w700, espacement: -0.3),
        headlineSmall: style(18, FontWeight.w600),
        titleLarge: style(16, FontWeight.w600),
        titleMedium: style(14, FontWeight.w600),
        bodyLarge: style(16, FontWeight.w400),
        bodyMedium: style(14, FontWeight.w400),
        bodySmall: style(12, FontWeight.w400, couleur: second),
        labelLarge: style(14, FontWeight.w600),
      ),
    );
  }
}

/// Fondu avec un léger glissement, en 220 ms. Sans animation si l'utilisateur
/// les a réduites.
class _TransitionFondue extends PageTransitionsBuilder {
  const _TransitionFondue();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 220);

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    final page = FondHalos(child: child);
    if (MediaQuery.disableAnimationsOf(context)) return page;
    final courbe =
        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: courbe,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.02), end: Offset.zero)
            .animate(courbe),
        child: page,
      ),
    );
  }
}

/// Transition native, pour conserver le geste de retour depuis le bord.
class _TransitionIos extends CupertinoPageTransitionsBuilder {
  const _TransitionIos();

  @override
  Widget buildTransitions<T>(
          PageRoute<T> route,
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child) =>
      super.buildTransitions(route, context, animation, secondaryAnimation,
          FondHalos(child: child));
}
