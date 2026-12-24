import 'package:flutter/material.dart';

import '../../models/matiere_model.dart';
import '../constants/app_colors.dart';

/// Chiffres de même largeur : les notes d'une colonne restent alignées.
const chiffresAlignes = [FontFeature.tabularFigures()];

/// Initiales de la matière dans un carré coloré.
class IconeMatiere extends StatelessWidget {
  final MatiereModel matiere;
  const IconeMatiere(this.matiere, {super.key});

  @override
  Widget build(BuildContext context) {
    final couleur = couleurPour(matiere.id);
    return ExcludeSemantics(
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: couleur.withAlpha(context.isDark ? 50 : 28),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(matiere.code,
            style: TextStyle(
                color: context.encre(couleur),
                fontWeight: FontWeight.w800,
                fontSize: 12)),
      ),
    );
  }
}

/// Note colorée selon la performance ([AppColors.noteColor]). La couleur ne dit
/// rien de la décision officielle, qui dépend du barème.
class PastilleNote extends StatelessWidget {
  final double? note;
  const PastilleNote(this.note, {super.key});

  @override
  Widget build(BuildContext context) {
    final couleur =
        note == null ? context.textSecondaryColor : AppColors.noteColor(note!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: couleur.withAlpha(context.isDark ? 45 : 25),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(note == null ? '—' : '${note!.toStringAsFixed(1)}/20',
          style: TextStyle(
              color: note == null ? couleur : context.encre(couleur),
              fontWeight: FontWeight.w800,
              fontFeatures: chiffresAlignes,
              fontSize: 14)),
    );
  }
}

/// Bandeau coloré en tête de page.
class BandeauPage extends StatelessWidget {
  /// Dégradé de l'espace si non précisé.
  final LinearGradient? gradient;
  final Widget child;
  const BandeauPage({super.key, this.gradient, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            gradient: gradient ?? context.accentDegrade,
            borderRadius: BorderRadius.circular(20)),
        child: child,
      );
}

/// Compteur coloré, à placer dans une [Row].
class Compteur extends StatelessWidget {
  final String label;
  final String valeur;
  final Color couleur;
  final IconData? icone;

  const Compteur({
    super.key,
    required this.label,
    required this.valeur,
    required this.couleur,
    this.icone,
  });

  @override
  Widget build(BuildContext context) {
    final encre = context.encre(couleur);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: couleur.withAlpha(context.isDark ? 40 : 20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: couleur.withAlpha(60)),
        ),
        child: Column(
          children: [
            if (icone != null) ...[
              Icon(icone, color: encre, size: 20),
              const SizedBox(height: 4),
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(valeur,
                  style: TextStyle(
                      color: encre, fontWeight: FontWeight.w800, fontSize: 19)),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: encre, fontSize: 11, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

/// Initiales d'une personne.
class Avatar extends StatelessWidget {
  final String nom;
  final Color? couleur;
  final double rayon;
  const Avatar(this.nom, {super.key, this.couleur, this.rayon = 18});

  static String initiales(String nom) => nom
      .trim()
      .split(RegExp(r'\s+'))
      .where((m) => m.isNotEmpty)
      .take(2)
      .map((m) => m.characters.first.toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final couleur = this.couleur ?? context.accent;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: rayon,
        backgroundColor: couleur.withAlpha(context.isDark ? 60 : 30),
        child: Text(initiales(nom),
            style: TextStyle(
                fontSize: rayon * 0.62,
                fontWeight: FontWeight.w700,
                color: context.encre(couleur))),
      ),
    );
  }
}
