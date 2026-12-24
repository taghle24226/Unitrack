import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Réglages d'affichage effectifs, posés une fois à la racine.
class Affichage extends InheritedWidget {
  /// Verre remplacé par une surface opaque : transparence réduite, contraste
  /// élevé, ou appareil trop lent.
  final bool opaque;
  const Affichage({super.key, required this.opaque, required super.child});

  static bool opaqueDe(BuildContext context) =>
      (context.dependOnInheritedWidgetOfExactType<Affichage>()?.opaque ??
          false) ||
      MediaQuery.highContrastOf(context);

  @override
  bool updateShouldNotify(Affichage ancien) => ancien.opaque != opaque;
}

/// Durée d'une transition, nulle si les animations sont réduites.
Duration dureeAnimation(BuildContext context, [int ms = 200]) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: ms);

/// Fond de page : deux halos discrets derrière le contenu. Peint une seule
/// fois, il ne coûte rien au défilement.
class FondHalos extends StatelessWidget {
  final Widget child;
  const FondHalos({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final uni = Affichage.opaqueDe(context);
    return ColoredBox(
      color: context.bgColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!uni)
            RepaintBoundary(
              child: CustomPaint(
                painter: _Halos(
                  context.accentFond,
                  context.isDark
                      ? const Color(0xFF3C8BD9)
                      : const Color(0xFF7FB2F0),
                  context.isDark ? 0.20 : 0.13,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _Halos extends CustomPainter {
  final Color premier, second;
  final double force;
  const _Halos(this.premier, this.second, this.force);

  @override
  void paint(Canvas canvas, Size size) {
    void halo(Offset centre, double rayon, Color couleur) {
      final zone = Rect.fromCircle(center: centre, radius: rayon);
      canvas.drawRect(
        zone,
        Paint()
          ..shader = RadialGradient(colors: [
            couleur.withValues(alpha: force),
            couleur.withValues(alpha: 0),
          ]).createShader(zone),
      );
    }

    final base = size.shortestSide.clamp(320.0, 720.0);
    halo(Offset(size.width * 0.92, base * 0.05), base * 0.85, premier);
    halo(Offset(size.width * 0.02, size.height * 0.82), base * 0.8, second);
  }

  @override
  bool shouldRepaint(_Halos a) =>
      a.premier != premier || a.second != second || a.force != force;
}

/// Panneau de verre dépoli : navigation, en-têtes et panneaux modaux.
///
/// Un flou coûte cher : jamais dans une ligne de liste, ni derrière un tableau,
/// une note ou un formulaire. Ces contenus utilisent `Carte`, opaque.
class Verre extends StatelessWidget {
  final Widget child;
  final BorderRadius rayon;

  /// Part de la surface dans le mélange : plus haut pour porter du texte long.
  final double densite;
  final bool ombre;

  /// Bord lumineux. Un en-tête collé au bord n'en a qu'en bas.
  final Border? bord;

  const Verre({
    super.key,
    required this.child,
    this.rayon = const BorderRadius.all(Radius.circular(24)),
    this.densite = 0.72,
    this.ombre = false,
    this.bord,
  });

  static const flou = 16.0;

  @override
  Widget build(BuildContext context) {
    final opaque = Affichage.opaqueDe(context);
    final sombre = context.isDark;
    final lumiere = opaque
        ? context.borderColor
        : Colors.white.withAlpha(sombre ? 32 : 190);
    final contenu = DecoratedBox(
      decoration: BoxDecoration(
        color: opaque
            ? context.surfaceColor
            : context.surfaceColor.withValues(alpha: densite),
        // Flutter n'accepte un arrondi qu'avec un bord uniforme.
        borderRadius: bord == null ? rayon : null,
        border: bord ?? Border.all(color: lumiere),
      ),
      child: child,
    );
    final panneau = ClipRRect(
      borderRadius: rayon,
      child: opaque
          ? contenu
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: flou, sigmaY: flou),
              child: contenu,
            ),
    );
    if (!ombre) return panneau;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: rayon,
        boxShadow: [
          BoxShadow(
            color: (sombre ? Colors.black : const Color(0xFF1B2B57))
                .withAlpha(sombre ? 90 : 30),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: panneau,
    );
  }
}

/// Fond d'une barre de titre, sous laquelle le contenu défile.
class FondBarre extends StatelessWidget {
  const FondBarre({super.key});

  @override
  Widget build(BuildContext context) => Verre(
        rayon: BorderRadius.zero,
        densite: 0.66,
        bord: Border(
            bottom: BorderSide(
                color:
                    context.borderColor.withAlpha(context.isDark ? 120 : 160),
                width: 0.5)),
        child: const SizedBox.expand(),
      );
}

/// Ouvre un panneau de verre depuis le bas de l'écran.
Future<T?> ouvrirPanneau<T>(BuildContext context, WidgetBuilder contenu) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      sheetAnimationStyle: AnimationStyle(
        duration: dureeAnimation(context, 240),
        reverseDuration: dureeAnimation(context, 180),
      ),
      builder: (ctx) => Verre(
        rayon: const BorderRadius.vertical(top: Radius.circular(24)),
        densite: 0.92,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: ctx.textHintColor.withAlpha(120),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Flexible(
              // Le contenu se règle sur la largeur du panneau, pas de l'écran.
              child: MediaQuery(
                data: MediaQuery.of(ctx).copyWith(
                    size: Size(min(MediaQuery.sizeOf(ctx).width, 640),
                        MediaQuery.sizeOf(ctx).height)),
                child: Material(
                    type: MaterialType.transparency,
                    child: Builder(builder: contenu)),
              ),
            ),
          ],
        ),
      ),
    );
