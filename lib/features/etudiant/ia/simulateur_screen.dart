import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/periode_widgets.dart';
import '../../../core/widgets/ui.dart';

class SimulateurScreen extends ConsumerStatefulWidget {
  const SimulateurScreen({super.key});

  @override
  ConsumerState<SimulateurScreen> createState() => _SimulateurScreenState();
}

class _SimulateurScreenState extends ConsumerState<SimulateurScreen> {
  /// Notes déplacées par l'étudiant. Les autres gardent leur moyenne réelle,
  /// ou [_hypothese] si la matière n'a pas encore de note.
  final _simulees = <String, double>{};

  static const _hypothese = 10.0;

  @override
  Widget build(BuildContext context) {
    final periode = ref.watch(periodeProvider);
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar:
          barreApp(t('Simulateur'), accueil: AppRoutes.prediction, actions: [
        TextButton(
          onPressed: _simulees.isEmpty ? null : () => setState(_simulees.clear),
          child: Text(t('Réinitialiser')),
        ),
      ]),
      body: VueAsync(
        valeur: ref.watch(releveProvider(periode)),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (releve) {
          final lignes = releve.lignes;
          if (lignes.isEmpty) {
            return EtatVide(
              icone: Icons.auto_graph_rounded,
              titre: t('Aucune matière à simuler'),
              message: t(
                  'Les matières de votre promotion ne sont pas encore créées.'),
            );
          }
          double note(LigneNote l) =>
              _simulees[l.matiere.id] ?? l.moyenne ?? _hypothese;
          final calcul = ref.watch(calculProvider);
          final config = releve.config;
          final moyenne = calcul.moyenneGenerale(
              lignes.map((l) => (note(l), l.matiere.coefficient)))!;
          final supposees = lignes
              .where((l) =>
                  l.moyenne == null && !_simulees.containsKey(l.matiere.id))
              .length;
          return Column(
            children: [
              Padding(
                padding: margesPage(context).copyWith(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SelecteurPeriode(),
                    BandeauPage(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    t('Moyenne simulée · {periode}',
                                        {'periode': nomPeriode(periode)}),
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 12)),
                                Text(
                                    moyenneTexte(moyenne,
                                        seuil: config.seuilSemestre),
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 36,
                                        fontFeatures: chiffresAlignes,
                                        letterSpacing: -1)),
                                Text(
                                    '/20 · ${t(calcul.getMention(moyenne, config))}',
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 14)),
                              ],
                            ),
                          ),
                          // La décision se prend par semestre, pas sur l'année.
                          if (periode != periodeAnnee)
                            Text(t(calcul.getStatut(moyenne, config)),
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      supposees == 0
                          ? t('Simulation : elle ne modifie pas vos notes.')
                          : tn(
                              supposees,
                              'Simulation : {n} matière sans note est supposée à 10/20.',
                              'Simulation : {n} matières sans note sont supposées à 10/20.'),
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondaryColor),
                    ),
                  ],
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
                    Text(t('Coeff. {n}', {'n': ligne.matiere.coefficient}),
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
            semanticFormatterCallback: (v) => t('{matiere}, {note} sur 20', {
              'matiere': ligne.matiere.nom,
              'note': v.toStringAsFixed(1),
            }),
            onChanged: onChange,
          ),
        ],
      ),
    );
  }
}
