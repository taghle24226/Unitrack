import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/etablissement_model.dart';

String libelleStructure(String type) => switch (type) {
      'campus' => t('Campus'),
      'faculte' => t('Faculté'),
      'departement' => t('Département'),
      _ => t('Salle'),
    };

/// Formations, campus, facultés, départements et salles.
class StructureScreen extends ConsumerStatefulWidget {
  final String? vue;
  const StructureScreen({super.key, this.vue});

  @override
  ConsumerState<StructureScreen> createState() => _StructureScreenState();
}

class _StructureScreenState extends ConsumerState<StructureScreen> {
  late String _vue = widget.vue ?? 'filieres';

  Future<void> _filiere(Filiere? f, List<Structure> s) => ouvrirFormulaire(
        context,
        titre: f == null ? t('Ajouter une formation') : f.label,
        champs: (_) => [
          if (f == null)
            ChampTexte('code', t('Code'),
                max: 12,
                code: true,
                aide: t('Court et définitif, par exemple INFO.')),
          ChampTexte('nom', t('Nom'), initiale: f?.nom ?? '', max: 120),
          ChampTexte('niveaux', t('Niveaux'),
              initiale: f?.niveaux.join(', ') ?? 'L1, L2, L3',
              aide: t('Séparés par des virgules.')),
          if (s.any((x) => x.type == 'campus'))
            ChampChoix('campusId', t('Campus'),
                requis: false,
                initiale: f?.campusId,
                options: [
                  for (final x in s)
                    if (x.type == 'campus') (x.id, x.nom),
                ]),
          if (s.any((x) => x.type == 'departement'))
            ChampChoix('departementId', t('Département'),
                requis: false,
                initiale: f?.departementId,
                options: [
                  for (final x in s)
                    if (x.type == 'departement') (x.id, x.nom),
                ]),
          if (f != null)
            ChampOui('active', t('Formation ouverte'), initiale: f.active),
        ],
        bouton: t('Enregistrer'),
        action: 'filiere.enregistrer',
        donnees: (v) => {
          'code': f?.code ?? '${v['code']}'.trim(),
          'nom': v['nom'],
          'niveaux': [
            for (final n in '${v['niveaux']}'.split(RegExp(r'[,;\s]+')))
              if (n.isNotEmpty) n,
          ],
          if ('${v['campusId'] ?? ''}'.isNotEmpty) 'campusId': v['campusId'],
          if ('${v['departementId'] ?? ''}'.isNotEmpty)
            'departementId': v['departementId'],
          'active': v['active'] ?? true,
        },
        succes: t('Formation enregistrée'),
      );

  Future<void> _structure(Structure? x, String type, List<Structure> s) {
    final parents = switch (type) {
      'faculte' => ['campus'],
      'departement' => ['faculte', 'campus'],
      'salle' => ['campus'],
      _ => const <String>[],
    };
    return ouvrirFormulaire(
      context,
      titre: x?.nom ?? t('Ajouter : {type}', {'type': libelleStructure(type)}),
      champs: (_) => [
        ChampTexte('nom', t('Nom'), initiale: x?.nom ?? '', max: 120),
        if (s.any((p) => parents.contains(p.type)))
          ChampChoix('parentId', t('Rattaché à'),
              requis: false,
              initiale: x?.parentId,
              options: [
                for (final p in s)
                  if (parents.contains(p.type)) (p.id, p.nom),
              ]),
        if (type == 'salle')
          ChampNombre('places', t('Places'),
              initiale: x?.places ?? 0, max: 10000),
        if (x != null) ChampOui('active', t('En service'), initiale: x.active),
      ],
      bouton: t('Enregistrer'),
      action: 'structure.enregistrer',
      donnees: (v) => {
        if (x != null) 'id': x.id,
        'type': type,
        'nom': v['nom'],
        if ('${v['parentId'] ?? ''}'.isNotEmpty) 'parentId': v['parentId'],
        'places': v['places'] ?? 0,
        'active': v['active'] ?? true,
      },
      succes: t('Structure enregistrée'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vue = _vue;
    final structures = ref.watch(structuresProvider);
    final filieres = ref.watch(filieresProvider);
    final s = structures.valueOrNull ?? const <Structure>[];
    final noms = {for (final x in s) x.id: x.nom};
    final onglets = [
      ChoixPastilles<String>(
        options: [
          ('filieres', t('Formations')),
          for (final x in ['campus', 'faculte', 'departement', 'salle'])
            (x, libelleStructure(x)),
        ],
        valeur: vue,
        onChange: (v) => setState(() => _vue = v),
      ),
      const SizedBox(height: 12),
    ];
    return PageListe(
      titre: t('Campus et formations'),
      accueil: AppRoutes.dashboardScolarite,
      boutonFlottant: FloatingActionButton.extended(
          onPressed: () =>
              vue == 'filieres' ? _filiere(null, s) : _structure(null, vue, s),
          icon: const Icon(Icons.add_rounded),
          label: Text(t('Ajouter'))),
      body: vue == 'filieres'
          ? VueAsync(
              valeur: filieres,
              reessayer: () => ref.invalidate(filieresProvider),
              contenu: (l) => ListeDonnees<Filiere>(
                key: const ValueKey('filieres'),
                cle: 'filieres',
                elements: l,
                entete: onglets,
                texte: (f) => f.label,
                vide: EtatVide(
                    icone: Icons.account_tree_rounded,
                    titre: t('Aucune formation ouverte'),
                    message: t(
                        'Ajoutez une filière et ses niveaux pour continuer.')),
                ligne: (context, f) => LigneDonnee(
                  icone: Icons.account_tree_rounded,
                  titre: f.label,
                  detail: [
                    f.niveaux.join(' · '),
                    noms[f.campusId] ?? '',
                    noms[f.departementId] ?? '',
                  ].where((x) => x.isNotEmpty).join(' — '),
                  etiquettes: [
                    if (!f.active)
                      Etiquette(t('Fermée'), couleur: AppColors.textHint),
                  ],
                  onTap: () => _filiere(f, s),
                ),
              ),
            )
          : VueAsync(
              valeur: structures,
              reessayer: () => ref.invalidate(structuresProvider),
              contenu: (tout) => ListeDonnees<Structure>(
                key: ValueKey(vue),
                cle: 'structures-$vue',
                elements: [
                  for (final x in tout)
                    if (x.type == vue) x,
                ],
                entete: onglets,
                texte: (x) => x.nom,
                vide: EtatVide(
                    icone: Icons.domain_rounded,
                    titre: t('Rien d\'enregistré ici')),
                ligne: (context, x) => LigneDonnee(
                  icone: switch (x.type) {
                    'campus' => Icons.location_city_rounded,
                    'salle' => Icons.meeting_room_rounded,
                    _ => Icons.domain_rounded,
                  },
                  titre: x.nom,
                  detail: [
                    noms[x.parentId] ?? '',
                    if (x.places > 0) tn(x.places, '{n} place', '{n} places'),
                  ].where((e) => e.isNotEmpty).join(' · '),
                  etiquettes: [
                    if (!x.active)
                      Etiquette(t('Hors service'), couleur: AppColors.textHint),
                  ],
                  onTap: () => _structure(x, x.type, s),
                ),
              ),
            ),
    );
  }
}
