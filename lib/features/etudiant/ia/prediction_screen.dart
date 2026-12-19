import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';

class PredictionScreen extends ConsumerWidget {
  const PredictionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: barreApp('Prédiction IA',
          accueil: AppRoutes.dashboardEtudiant,
          actions: [
            TextButton(
              onPressed: () => context.ouvrir(AppRoutes.simulateur),
              child: const Text('Simulateur',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ]),
      body: VueAsync(
        valeur: ref.watch(releveProvider),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (lignes) {
          final calcul = ref.watch(calculProvider);
          final moyenne = calcul.moyenneGenerale(
              lignes.map((l) => (l.moyenne, l.matiere.coefficient)));
          if (moyenne == null) {
            return EtatVide(
              icone: Icons.auto_graph_rounded,
              titre: 'Pas encore de note à analyser',
              message: 'La prédiction s\'affichera dès votre première note. En '
                  'attendant, testez des notes dans le simulateur.',
              action: OutlinedButton(
                onPressed: () => context.ouvrir(AppRoutes.simulateur),
                child: const Text('Ouvrir le simulateur'),
              ),
            );
          }
          final config = ref.watch(configCalculProvider).requireValue;
          final couleur = AppColors.noteColor(moyenne);
          final seuil = config.seuilSemestre;
          return ListView(
            padding: margesPage(context),
            children: [
              BandeauPage(
                gradient: degrade(
                    HSLColor.fromColor(couleur).withLightness(0.36).toColor()),
                child: Column(
                  children: [
                    const Text('Moyenne projetée avec vos notes actuelles',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13)),
                    Text(moyenne.toStringAsFixed(2),
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 48,
                            letterSpacing: -2)),
                    Text('sur 20 · ${calcul.getMention(moyenne, config)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 15)),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: moyenne / 20,
                        backgroundColor: Colors.white.withAlpha(60),
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Seuil du semestre : ${seuil.toStringAsFixed(1)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const TitreSection('Analyse par matière'),
              const SizedBox(height: 12),
              for (final l in lignes)
                if (l.moyenne != null)
                  _Analyse(
                    ligne: l,
                    seuil: config.seuilMatiere,
                    examen: calcul.examenPourAtteindre(
                        config.seuilMatiere, l.note, l.matiere, config),
                  ),
              const SizedBox(height: 8),
              BandeauInfo(
                moyenne >= seuil
                    ? 'Vous êtes sur la bonne voie. Concentrez-vous sur les '
                        'matières en dessous de 12 pour améliorer votre mention.'
                    : 'Votre moyenne est sous le seuil. Travaillez en priorité les '
                        'matières signalées et parlez-en à vos enseignants.',
                icone: Icons.lightbulb_rounded,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Analyse extends StatelessWidget {
  final LigneNote ligne;
  final double seuil;
  final double? examen;
  const _Analyse(
      {required this.ligne, required this.seuil, required this.examen});

  @override
  Widget build(BuildContext context) {
    final note = ligne.moyenne!;
    final couleur = AppColors.noteColor(note);
    final String? conseil = examen == null
        ? (note < seuil ? 'Sous le seuil de validation' : null)
        : examen! > 20
            ? 'Seuil de ${seuil.toStringAsFixed(0)} hors d\'atteinte avec l\'examen seul'
            : 'Il faut ${examen!.toStringAsFixed(1)}/20 à l\'examen pour valider';
    final alerte = note < seuil || (examen ?? 0) > 10;
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      bordure: alerte ? AppColors.danger.withAlpha(90) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(ligne.matiere.nom,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: context.textPrimaryColor)),
              ),
              PastilleNote(note),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: note / 20,
              backgroundColor: couleur.withAlpha(35),
              valueColor: AlwaysStoppedAnimation(couleur),
              minHeight: 6,
            ),
          ),
          if (conseil != null) ...[
            const SizedBox(height: 8),
            Text(conseil,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: alerte
                        ? context.encre(AppColors.danger)
                        : context.textSecondaryColor)),
          ],
        ],
      ),
    );
  }
}
