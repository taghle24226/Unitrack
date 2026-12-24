import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/montants.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../models/promo.dart';

typedef _Filtres = ({String annee, String campus, String filiere});

/// Chiffres calculés par le serveur, sans aucun nom d'étudiant.
final _rapportProvider =
    FutureProvider.autoDispose.family<Fiche, _Filtres>((ref, f) async {
  final id = ref.watch(institutionIdProvider);
  return Fiche.reponse(
      await ref.watch(backendProvider).appeler('rapports.lire', {
    'institutionId': id,
    'annee': f.annee,
    'campusId': f.campus,
    'filiere': f.filiere,
  }));
});

/// Effectifs, assiduité, résultats et finances par campus, année et formation.
class StatistiquesScreen extends ConsumerStatefulWidget {
  final List<Promo> promos;
  const StatistiquesScreen({super.key, required this.promos});

  @override
  ConsumerState<StatistiquesScreen> createState() => _StatistiquesScreenState();
}

class _StatistiquesScreenState extends ConsumerState<StatistiquesScreen> {
  String? _annee;
  String _campus = '', _filiere = '';

  static String _part(int n, int total) =>
      total == 0 ? '—' : '${(n * 100 / total).round()} %';

  @override
  Widget build(BuildContext context) {
    final enCours = ref.watch(anneeEnCoursProvider);
    final debut = int.tryParse(enCours.split('-').first) ?? DateTime.now().year;
    final filtres = (
      annee: _annee ?? enCours,
      campus: _campus,
      filiere: _filiere,
    );
    final rapport = ref.watch(_rapportProvider(filtres));
    final campus = [
      for (final s in ref.watch(structuresProvider).valueOrNull ?? const [])
        if (s.type == 'campus') (s.id as String, s.nom as String),
    ];
    return PageListe(
      titre: t('Statistiques'),
      accueil: AppRoutes.dashboardScolarite,
      actions: [
        BoutonExport(
          nom: 'rapport-${filtres.annee}',
          colonnes: [
            t('Promotion'), t('Étudiants'), t('Absences'), //
            t('Absences justifiées'), t('Résultats publiés'), t('Admis'),
          ],
          lignes: () => [
            for (final p
                in rapport.valueOrNull?.fiches('promos') ?? const <Fiche>[])
              [
                p.texte('promoId').replaceAll('_', ' '), //
                for (final c in [
                  'etudiants', 'absences', 'justifiees', 'publies', 'admis', //
                ])
                  p.entier(c),
              ],
          ],
        ),
      ],
      body: ListView(
        padding: margesPage(context, haut: 16, sousBarre: true),
        children: [
          Wrap(spacing: 10, runSpacing: 10, children: [
            _choix(
                t('Année'),
                filtres.annee,
                [
                  for (var a = debut; a > debut - 5; a--)
                    ('$a-${a + 1}', '$a-${a + 1}'),
                ],
                (v) => setState(() => _annee = v)),
            if (campus.isNotEmpty)
              _choix(t('Campus'), _campus, [('', t('Tous')), ...campus],
                  (v) => setState(() => _campus = v)),
            _choix(
                t('Formation'),
                _filiere,
                [
                  ('', t('Toutes')),
                  for (final f in {for (final p in widget.promos) p.filiere})
                    (f, f),
                ],
                (v) => setState(() => _filiere = v)),
          ]),
          const SizedBox(height: 16),
          VueAsync(
            valeur: rapport,
            reessayer: () => ref.invalidate(_rapportProvider(filtres)),
            contenu: (r) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _rapport(r)),
          ),
        ],
      ),
    );
  }

  Widget _choix(String label, String valeur, List<(String, String)> options,
          ValueChanged<String> change) =>
      SizedBox(
        width: 200,
        child: DropdownButtonFormField<String>(
          key: ValueKey('$label$valeur'),
          initialValue: valeur,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            for (final (v, nom) in options)
              DropdownMenuItem(
                  value: v, child: Text(nom, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => change(v ?? ''),
        ),
      );

  List<Widget> _rapport(Fiche r) {
    final promos = r.fiches('promos');
    int somme(String c) => promos.fold(0, (s, p) => s + p.entier(c));
    if (promos.isEmpty) {
      return [
        EtatVide(
            icone: Icons.analytics_rounded,
            titre: t('Aucune inscription pour ce choix')),
      ];
    }
    final finances = r.sous('finances');
    final devise = finances.texte('devise');
    return [
      Row(children: [
        Compteur(
            label: t('Étudiants'),
            valeur: '${somme('etudiants')}',
            couleur: context.accentFond,
            icone: Icons.school_rounded),
        const SizedBox(width: 10),
        Compteur(
            label: t('Absences'),
            valeur: '${somme('absences')}',
            couleur: AppColors.amber,
            icone: Icons.event_busy_rounded),
        const SizedBox(width: 10),
        Compteur(
            label: t('Admis'),
            valeur: _part(somme('admis'), somme('publies')),
            couleur: AppColors.success,
            icone: Icons.workspace_premium_rounded),
      ]),
      const SizedBox(height: 8),
      Text(
          t('« Admis » compte les résultats de semestre publiés, et rien d\'autre. Les absences sont celles enregistrées par les enseignants.'),
          style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
      if (devise.isNotEmpty) ...[
        const SizedBox(height: 20),
        CarteInfos(titre: t('Frais de scolarité'), lignes: [
          (t('Total'), montantTexte(finances.entier('total'), devise)),
          (t('Remise'), montantTexte(finances.entier('remise'), devise)),
          (t('Réglé'), montantTexte(finances.entier('paye'), devise)),
          (t('Reste'), montantTexte(finances.entier('solde'), devise)),
        ]),
      ],
      const SizedBox(height: 20),
      TitreSection(t('Par promotion')),
      const SizedBox(height: 10),
      for (final p in promos) ...[
        LigneDonnee(
          icone: Icons.groups_rounded,
          titre: p.texte('promoId').replaceAll('_', ' '),
          detail: [
            tn(p.entier('absences'), '{n} absence', '{n} absences'),
            if (p.entier('publies') > 0)
              t('{part} admis sur {n} résultats publiés', {
                'part': _part(p.entier('admis'), p.entier('publies')),
                'n': p.entier('publies'),
              })
            else
              t('Aucun résultat publié'),
          ].join(' · '),
          valeur: '${p.entier('etudiants')}',
        ),
        const SizedBox(height: 8),
      ],
    ];
  }
}
