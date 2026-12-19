import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';

class SimulateurScreen extends ConsumerStatefulWidget {
  const SimulateurScreen({super.key});

  @override
  ConsumerState<SimulateurScreen> createState() => _SimulateurScreenState();
}

class _SimulateurScreenState extends ConsumerState<SimulateurScreen> {
  /// Notes déplacées par l'étudiant. Les autres gardent leur moyenne réelle,
  /// ou 10 si la matière n'a pas encore de note.
  final _simulees = <String, double>{};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: barreApp('Simulateur', accueil: AppRoutes.prediction, actions: [
        TextButton(
          onPressed: _simulees.isEmpty ? null : () => setState(_simulees.clear),
          child: const Text('Réinitialiser'),
        ),
      ]),
      body: VueAsync(
        valeur: ref.watch(releveProvider),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (lignes) {
          if (lignes.isEmpty) {
            return const EtatVide(
              icone: Icons.auto_graph_rounded,
              titre: 'Aucune matière à simuler',
              message:
                  'Les matières de votre promotion ne sont pas encore créées.',
            );
          }
          double note(LigneNote l) =>
              _simulees[l.matiere.id] ?? l.moyenne ?? 10;
          final calcul = ref.watch(calculProvider);
          final config = ref.watch(configCalculProvider).requireValue;
          final moyenne = calcul.moyenneGenerale(
              lignes.map((l) => (note(l), l.matiere.coefficient)))!;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: BandeauPage(
                  gradient: degrade(
                      HSLColor.fromColor(AppColors.noteColor(moyenne))
                          .withLightness(0.36)
                          .toColor()),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Simulation en temps réel',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 12)),
                            Text(moyenne.toStringAsFixed(2),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 36,
                                    letterSpacing: -1)),
                            Text('/20 · ${calcul.getMention(moyenne, config)}',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 14)),
                          ],
                        ),
                      ),
                      Text(calcul.getStatut(moyenne, config),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: margesPage(context, haut: 0),
                  children: [
                    for (final l in lignes)
                      _Curseur(
                        ligne: l,
                        note: note(l),
                        onChange: (v) =>
                            setState(() => _simulees[l.matiere.id] = v),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Curseur extends StatelessWidget {
  final LigneNote ligne;
  final double note;
  final ValueChanged<double> onChange;
  const _Curseur(
      {required this.ligne, required this.note, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final couleur = couleurPour(ligne.matiere.id);
    return Carte(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ligne.matiere.nom,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: context.textPrimaryColor)),
                    Text('Coeff. ${ligne.matiere.coefficient}',
                        style: TextStyle(
                            fontSize: 11, color: context.textSecondaryColor)),
                  ],
                ),
              ),
              PastilleNote(note),
            ],
          ),
          Slider(
            value: note,
            max: 20,
            divisions: 40,
            activeColor: couleur,
            inactiveColor: couleur.withAlpha(45),
            label: note.toStringAsFixed(1),
            semanticFormatterCallback: (v) =>
                '${ligne.matiere.nom}, ${v.toStringAsFixed(1)} sur 20',
            onChanged: onChange,
          ),
        ],
      ),
    );
  }
}
