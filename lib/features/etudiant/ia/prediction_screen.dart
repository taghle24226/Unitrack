import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/periode_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../services/calcul_service.dart';

/// « Objectifs et simulation » : ce que donnent les notes déjà saisies, et la
/// note d'examen à viser. C'est un calcul, pas une prédiction.
class PredictionScreen extends ConsumerStatefulWidget {
  const PredictionScreen({super.key});

  @override
  ConsumerState<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends ConsumerState<PredictionScreen> {
  /// Moyenne visée dans chaque matière, `null` pour le seuil de validation.
  double? _objectif;

  @override
  Widget build(BuildContext context) {
    final periode = ref.watch(periodeProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Objectifs et simulation'),
          accueil: AppRoutes.dashboardEtudiant,
          actions: [
            TextButton(
              onPressed: () => context.ouvrir(AppRoutes.simulateur),
              child: Text(t('Simulateur'),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
          verre: true),
      body: VueAsync(
        valeur: ref.watch(releveProvider(periode)),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (releve) {
          final calcul = ref.watch(calculProvider);
          final moyenne = releve.moyenne;
          final config = releve.config;
          final vide = moyenne == null;
          final objectif = _objectif ?? config.seuilMatiere;
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              const SelecteurPeriode(),
              if (vide)
                EtatVide(
                  icone: Icons.auto_graph_rounded,
                  titre: t('Pas encore de note à analyser'),
                  message: t('Le calcul s\'affichera dès votre première note. '
                      'En attendant, testez des notes dans le simulateur.'),
                  action: OutlinedButton(
                    onPressed: () => context.ouvrir(AppRoutes.simulateur),
                    child: Text(t('Ouvrir le simulateur')),
                  ),
                )
              else ...[
                _Projection(releve: releve, moyenne: moyenne),
                const SizedBox(height: 20),
                TitreSection(t('Moyenne visée par matière')),
                const SizedBox(height: 10),
                ChoixPastilles<double?>(
                  options: [
                    (
                      null,
                      t('Seuil ({seuil})',
                          {'seuil': nombre(config.seuilMatiere)})
                    ),
                    for (final v in const [10.0, 12.0, 14.0, 16.0])
                      if (v > config.seuilMatiere) (v, nombre(v)),
                  ],
                  valeur: _objectif,
                  onChange: (v) => setState(() => _objectif = v),
                ),
                const SizedBox(height: 12),
                for (final l in releve.lignes)
                  if (l.note != null && !l.note!.estVide)
                    _Analyse(
                      ligne: l,
                      objectif: objectif,
                      examen: calcul.viserExamen(
                          objectif, l.note, l.matiere, config),
                    ),
                const SizedBox(height: 8),
                BandeauInfo(
                  t('Comment ce calcul est fait : chaque moyenne utilise '
                      'uniquement les notes déjà saisies, pondérées par le '
                      'barème de la scolarité. Pour la note à viser, un TD ou '
                      'un TP pas encore saisi compte pour 0. Ce n\'est ni une '
                      'probabilité ni une décision.'),
                  icone: Icons.calculate_rounded,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Projection extends ConsumerWidget {
  final Releve releve;
  final double moyenne;
  const _Projection({required this.releve, required this.moyenne});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seuil = releve.config.seuilSemestre;
    final saisies = releve.lignes.where((l) => l.moyenne != null).length;
    return BandeauPage(
      child: Column(
        children: [
          Text(
              t('Moyenne avec vos notes actuelles · {periode}',
                  {'periode': nomPeriode(releve.periode)}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 13)),
          Text(moyenneTexte(moyenne, seuil: seuil),
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 48,
                  fontFeatures: chiffresAlignes,
                  letterSpacing: -2)),
          Text(
              t('sur 20 · {n} matière(s) notée(s) sur {total}',
                  {'n': saisies, 'total': releve.lignes.length}),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14)),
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
          if (releve.periode != periodeAnnee) ...[
            const SizedBox(height: 8),
            Text(t('Seuil du semestre : {seuil}', {'seuil': nombre(seuil)}),
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

class _Analyse extends StatelessWidget {
  final LigneNote ligne;
  final double objectif;
  final ObjectifExamen examen;
  const _Analyse(
      {required this.ligne, required this.objectif, required this.examen});

  String get _conseil {
    final cible = {'objectif': nombre(objectif)};
    return switch (examen.etat) {
      EtatObjectif.dejaPasse when examen.manquantes.isNotEmpty => t(
          'Examen déjà noté. Il manque : {notes}.',
          {'notes': examen.manquantes.join(', ')}),
      EtatObjectif.dejaPasse =>
        CalculService.atteint(examen.moyenneObtenue!, objectif)
            ? t('Examen déjà noté : {objectif} est atteint.', cible)
            : t('Examen déjà noté : {objectif} n\'est pas atteint.', cible),
      EtatObjectif.poidsNul => t('L\'examen ne compte pas dans cette matière.'),
      EtatObjectif.dejaAtteint => t(
          '{objectif} est déjà atteint, quelle que soit la note d\'examen.',
          cible),
      EtatObjectif.atteignable => t(
            'Il faut {note} à l\'examen pour atteindre {objectif} '
            '(moyenne obtenue : {moyenne}).',
            {
              'note': valeurLtr('${examen.note!.toStringAsFixed(1)}/20'),
              'moyenne': moyenneTexte(examen.moyenneObtenue!, seuil: objectif),
              ...cible,
            }),
      EtatObjectif.horsAtteinte =>
        t('{objectif} est hors d\'atteinte avec l\'examen seul.', cible),
      EtatObjectif.objectifInvalide =>
        t('Un objectif ne peut pas dépasser 20.'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final n = ligne.note!;
    final composantes = [
      ('TD', n.td),
      if (ligne.matiere.aTP) ('TP', n.tp),
      (t('Examen'), n.examen),
    ];
    final alerte = examen.etat == EtatObjectif.horsAtteinte ||
        (examen.etat == EtatObjectif.dejaPasse &&
            !CalculService.atteint(examen.moyenneObtenue!, objectif));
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
              PastilleNote(ligne.moyenne),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (nom, valeur) in composantes)
                Etiquette('$nom ${valeur == null ? '—' : nombre(valeur)}',
                    couleur: valeur == null
                        ? context.textSecondaryColor
                        : AppColors.primary),
            ],
          ),
          const SizedBox(height: 8),
          Text(_conseil,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: alerte
                      ? context.encre(AppColors.danger)
                      : context.textPrimaryColor)),
          if (examen.etat == EtatObjectif.atteignable &&
              examen.manquantes.isNotEmpty)
            Text(
                t('Hypothèse : {notes} pas encore saisi, compté 0.',
                    {'notes': examen.manquantes.join(', ')}),
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor)),
        ],
      ),
    );
  }
}
