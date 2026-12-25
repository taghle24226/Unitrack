import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'affectation.dart';
import 'champs_reseau.dart';
import 'commun.dart';
import 'disponibilites.dart';
import 'offre_widgets.dart';

// Offres d'un établissement : saisie, relecture, publication et clôture.

Future<void> saisirOffre(BuildContext context, WidgetRef ref,
    [Fiche? o]) async {
  final calendrier = ref.read(calendrierProvider);
  final campus = [
    for (final s in ref.read(structuresProvider).valueOrNull ?? const [])
      if (s.type == 'campus' && s.active) (s.id as String, s.nom as String),
  ];
  final ville = ref.read(etablissementProvider).valueOrNull?.ville ?? '';
  final cle = nouvelleCle();
  final f = o ?? const Fiche('', {});
  final limite = o?.date('limite');
  final r = await ouvrirFormulaire(
    context,
    titre: o == null ? t('Rechercher un enseignant') : t('Modifier l\'offre'),
    message: t(
        'L\'offre reste un brouillon jusqu\'à votre confirmation à l\'étape suivante.'),
    champs: (v) => [
      ChampChoix('type', t('Type de mission'),
          initiale: o?.texte('type') ?? 'reguliere',
          options: [for (final x in typesOffre) (x, libelleTypeOffre(x))]),
      ChampTexte('matiere', t('Matière'),
          max: 120, initiale: f.texte('matiere')),
      champDisciplines('disciplines', t('Disciplines'), f.textes('disciplines'),
          max: 5,
          aide:
              t('Les enseignants abonnés à ces disciplines seront prévenus.')),
      ChampPlusieurs('niveaux', t('Niveaux'),
          requis: false,
          initiale: f.textes('niveaux'),
          options: [for (final n in niveauxCours) (n, libelleNiveau(n))]),
      ChampDate('du', t('À partir du'), initiale: o?.texte('du')),
      ChampDate('au', t('Jusqu\'au'), initiale: o?.texte('au')),
      ChampOui('flexible', t('Horaires adaptables'),
          initiale: f.oui('flexible'),
          aide: t('L\'enseignant pourra proposer d\'autres créneaux.')),
      champPlages('plages', t('Créneaux'),
          [for (final p in f.fiches('plages')) p.donnees],
          requis: v['flexible'] != true, aide: heureDe(calendrier.fuseau)),
      champDates('exceptions', t('Dates sans cours'), f.textes('exceptions')),
      ChampNombre('hebdo', t('Heures par semaine'),
          requis: false,
          max: 60,
          initiale: f.entier('volumeHebdo') == 0
              ? null
              : f.entier('volumeHebdo') ~/ 60),
      ChampNombre('total', t('Heures au total'),
          requis: false,
          max: 1000,
          initiale: f.entier('volumeTotal') == 0
              ? null
              : f.entier('volumeTotal') ~/ 60),
      ChampChoix('modalite', t('Façon d\'enseigner'),
          initiale: o?.texte('modalite') ??
              (v['type'] == 'distance' ? 'distance' : 'presentiel'),
          options: [for (final m in modalites) (m, libelleModalite(m))]),
      if (v['modalite'] != 'distance') ...[
        ChampTexte('ville', t('Ville'),
            requis: false, max: 80, initiale: o?.texte('ville') ?? ville),
        ChampTexte('lieu', t('Lieu'),
            requis: false,
            max: 160,
            initiale: f.texte('lieu'),
            aide: t('Bâtiment ou adresse.')),
      ],
      if (campus.isNotEmpty)
        ChampChoix('campusId', t('Campus'),
            requis: false, initiale: f.texte('campusId'), options: campus),
      ChampPlusieurs('langues', t('Langues d\'enseignement'),
          requis: false,
          initiale: f.textes('langues'),
          options: [for (final l in languesCours) (l, libelleLangue(l))]),
      ChampDate('limite', t('Réponse avant le'),
          initiale: limite == null
              ? null
              : CalendrierUniversitaire.cleJour(calendrier.jour(limite))),
      if (v['type'] == 'remplacement')
        ChampNombre('reponseHeures', t('Délai de réponse en heures'),
            requis: false,
            max: 168,
            initiale: o == null ? 24 : f.entier('reponseHeures'),
            aide: t('Passé ce délai, l\'offre se ferme d\'elle-même.')),
      ChampMontant('remuneration', t('Rémunération'),
          requis: false,
          devise: 'MRU',
          initiale:
              f.entier('remuneration') == 0 ? null : f.entier('remuneration'),
          aide: t('Versée par l\'établissement. UniTrack ne prélève rien.')),
      if (((v['remuneration'] as int?) ?? 0) > 0)
        ChampChoix('uniteRemuneration', t('Unité'),
            initiale: f.texte('uniteRemuneration').isEmpty
                ? 'heure'
                : f.texte('uniteRemuneration'),
            options: [
              for (final u in ['heure', 'seance', 'forfait'])
                (u, libelleRemuneration(u)),
            ]),
      ChampTexte('pieces', t('Pièces souhaitées'),
          requis: false,
          max: 300,
          initiale: f.textes('pieces').join(', '),
          aide: t('Séparées par des virgules.')),
      ChampTexte('details', t('Détails'),
          requis: false, lignes: 4, max: 2000, initiale: f.texte('details')),
      if (o == null || o.texte('statut') == 'brouillon')
        ChampOui('modele', t('Garder comme modèle réutilisable'),
            initiale: f.oui('modele')),
    ],
    bouton: t('Continuer'),
    action: 'recrutement.offre',
    donnees: (v) => {
      if (o != null) 'id': o.id else 'cle': cle,
      'type': v['type'],
      'matiere': v['matiere'],
      for (final c in ['disciplines', 'niveaux', 'exceptions', 'langues'])
        c: [...v[c]! as Iterable],
      'du': v['du'],
      'au': v['au'],
      'flexible': v['flexible'],
      'plages': v['plages'],
      'volumeHebdo': ((v['hebdo'] as int?) ?? 0) * 60,
      'volumeTotal': ((v['total'] as int?) ?? 0) * 60,
      'modalite': v['modalite'],
      if (v['modalite'] != 'distance') ...{
        'ville': v['ville'],
        'lieu': v['lieu'],
      },
      'campusId': v['campusId'] ?? '',
      'limite': finDeJour('${v['limite']}', calendrier.fuseau),
      if (v['type'] == 'remplacement') 'reponseHeures': v['reponseHeures'] ?? 0,
      if (((v['remuneration'] as int?) ?? 0) > 0) ...{
        'remuneration': v['remuneration'],
        'uniteRemuneration': v['uniteRemuneration'],
      },
      'pieces': lignesSaisies(v['pieces']),
      'details': v['details'],
      'modele': v['modele'] ?? false,
    },
  );
  final id = '${r?['id'] ?? ''}';
  if (id.isNotEmpty && context.mounted) {
    if (o == null) context.ouvrir('${AppRoutes.recrutement}/offres/$id');
    afficherMessage(
        context, t('Offre enregistrée. Relisez-la, puis publiez-la.'));
  }
}

/// Annonce combien de personnes seront prévenues, puis publie cette version.
Future<void> publierOffre(BuildContext context, WidgetRef ref, Fiche o) async {
  final r = await agir(context, ref, 'recrutement.apercu', {'id': o.id});
  if (r == null || !context.mounted) return;
  final n = (r['abonnes'] as num?)?.toInt() ?? 0;
  if (!await confirmer(
    context,
    titre: t('Publier cette offre ?'),
    message: [
      n == 0
          ? t(
              'Personne n\'est encore abonné à ces disciplines. L\'offre sera visible de tous les enseignants vérifiés.')
          : tn(
              n,
              '{n} enseignant abonné à ces disciplines sera prévenu, selon ses préférences.',
              '{n} enseignants abonnés à ces disciplines seront prévenus, selon leurs préférences.'),
      t('Aucun nom ne vous est communiqué tant qu\'ils n\'ont pas répondu.'),
    ].join('\n\n'),
    action: t('Publier'),
  )) {
    return;
  }
  if (context.mounted) {
    await agir(context, ref, 'recrutement.publier',
        {'id': o.id, 'version': r['version']}, t('Offre publiée'));
  }
}

class OngletOffresEtablissement extends ConsumerWidget {
  const OngletOffresEtablissement({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(structuresProvider);
    return ListeOnglet(
      liste: ListeReseau.offresEtablissement,
      cle: 'offres-etablissement',
      texte: texteOffre,
      ligne: (context, o) => LigneOffre(o,
          cotePublic: false,
          onTap: () =>
              context.ouvrir('${AppRoutes.recrutement}/offres/${o.id}')),
      filtres: [
        Filtre(
            'statut',
            t('État'),
            [
              for (final s in [
                'brouillon', 'publiee', 'pourvue', 'expiree', 'annulee', //
              ])
                (s, libelleStatutOffre(s)),
              ('modele', t('Modèles')),
            ],
            (o, v) => v == 'modele' ? o.oui('modele') : o.texte('statut') == v),
        Filtre(
            'type',
            t('Type'),
            [
              for (final x in typesOffre) (x, libelleTypeOffre(x)),
            ],
            (o, v) => o.texte('type') == v),
      ],
      entete: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BoutonAction(
              t('Rechercher un enseignant'), () => saisirOffre(context, ref),
              icone: Icons.add_rounded, principal: true),
        ),
        const SizedBox(height: 14),
      ],
      vide: EtatVide(
        icone: Icons.work_outline_rounded,
        titre: t('Aucune offre'),
        message: t(
            'Décrivez le cours à assurer : les enseignants de la discipline seront prévenus après votre accord.'),
      ),
    );
  }
}

/// Offre de l'établissement ouvert, avec ses réponses.
class OffreEtablissementScreen extends ConsumerWidget {
  final String id;
  const OffreEtablissementScreen({super.key, required this.id});

  Future<void> _dupliquer(BuildContext context, WidgetRef ref, Fiche o) async {
    final cle = nouvelleCle();
    final r = await ouvrirFormulaire(
      context,
      titre: t('Dupliquer l\'offre'),
      champs: (_) => [
        ChampChoix('decalage', t('Nouvelles dates'), initiale: '0', options: [
          ('0', t('Mêmes dates')),
          ('28', t('Quatre semaines plus tard')),
          ('154', t('Semestre suivant (22 semaines)')),
          ('364', t('Année suivante')),
        ]),
        ChampOui('modele', t('Garder comme modèle réutilisable')),
      ],
      bouton: t('Créer le brouillon'),
      action: 'recrutement.dupliquer',
      donnees: (v) => {
        'id': o.id,
        'cle': cle,
        'decalageJours': int.parse('${v['decalage']}'),
        'modele': v['modele'],
      },
    );
    final copie = '${r?['id'] ?? ''}';
    if (copie.isNotEmpty && context.mounted) {
      context.ouvrir('${AppRoutes.recrutement}/offres/$copie');
    }
  }

  Future<void> _cloturer(
      BuildContext context, WidgetRef ref, Fiche o, String statut) async {
    if (!await confirmer(context,
        titre: statut == 'pourvue'
            ? t('Déclarer l\'offre pourvue ?')
            : t('Annuler l\'offre ?'),
        message: t(
            'La diffusion s\'arrête et les candidats encore en attente sont prévenus.'),
        action: t('Clôturer'),
        danger: statut == 'annulee')) {
      return;
    }
    if (context.mounted) {
      await agir(context, ref, 'recrutement.cloturer',
          {'id': o.id, 'statut': statut}, t('Offre clôturée'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(offreProvider(id));
    ref.watch(structuresProvider);
    final reponses = peutIci(ref, 'recrutement.repondre')
        ? ref.watch(listeReseauProvider(ListeReseau.candidaturesEtablissement))
        : null;
    final miennes = [
      for (final c in reponses?.valueOrNull?.elements ?? const <Fiche>[])
        if (c.texte('offreId') == id) c,
    ];
    final cloture = peutIci(ref, 'recrutement.cloturer');
    return PageDetail(
      titre: valeur.valueOrNull?.texte('matiere') ?? t('Offre'),
      accueil: AppRoutes.recrutement,
      valeur: valeur,
      reessayer: () => ref.invalidate(offreProvider(id)),
      absent: t('Cette offre n\'existe plus.'),
      contenu: (o) {
        final statut = o.texte('statut');
        final modifiable = statut == 'brouillon' || statut == 'publiee';
        final aRepublier = statut == 'publiee' &&
            o.entier('version') != o.entier('versionAlerte');
        return [
          Wrap(spacing: 8, runSpacing: 8, children: [
            Etiquette(
                o.oui('modele') ? t('Modèle') : libelleStatutOffre(statut),
                couleur: couleurStatut(statut)),
          ]),
          if (statut == 'brouillon')
            BandeauInfo(
                t('Ce brouillon n\'est visible que de votre équipe de recrutement.'),
                icone: Icons.visibility_off_rounded),
          if (aRepublier)
            BandeauInfo(t(
                'Modifiée depuis la dernière alerte. Publiez de nouveau pour prévenir les enseignants une seule fois de plus.')),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (statut == 'brouillon' || aRepublier)
              BoutonAction(
                  aRepublier ? t('Prévenir du changement') : t('Publier'),
                  () => publierOffre(context, ref, o),
                  icone: Icons.campaign_rounded,
                  principal: true),
            if (modifiable)
              BoutonAction(t('Modifier'), () => saisirOffre(context, ref, o),
                  icone: Icons.edit_rounded),
            BoutonAction(t('Dupliquer'), () => _dupliquer(context, ref, o),
                icone: Icons.copy_rounded),
            if (peutIci(ref, 'recrutement.affecter'))
              BoutonAction(
                  t('Recruteurs'),
                  () => affecterRecruteurs(context, ref,
                      offreId: o.id, actuels: o.textes('recruteurs')),
                  icone: Icons.group_add_rounded),
            if (cloture && (statut == 'publiee' || statut == 'expiree'))
              BoutonAction(t('Offre pourvue'),
                  () => _cloturer(context, ref, o, 'pourvue'),
                  icone: Icons.check_circle_outline_rounded),
            if (cloture && statut == 'publiee')
              BoutonAction(t('Annuler l\'offre'),
                  () => _cloturer(context, ref, o, 'annulee'),
                  icone: Icons.cancel_outlined, danger: true),
            if (statut == 'brouillon')
              BoutonAction(t('Supprimer'), () async {
                final fait = await agir(context, ref, 'recrutement.supprimer',
                    {'id': o.id}, t('Brouillon supprimé'));
                if (fait != null && context.mounted) {
                  Navigator.maybePop(context);
                }
              }, icone: Icons.delete_outline_rounded, danger: true),
          ]),
          if (reponses != null) ...[
            TitreSection(t('Échanges ({n})', {'n': miennes.length})),
            if (miennes.isEmpty)
              Text(statut == 'publiee'
                  ? t('Aucune réponse pour le moment.')
                  : t('Aucune réponse à cette offre.'))
            else
              Column(children: [
                for (final c in miennes) ...[
                  LigneDonnee(
                    icone: Icons.person_rounded,
                    titre: c.texte('nom'),
                    detail: libelleGenre(c, Cote.etablissement),
                    etiquettes: [
                      Etiquette(libelleEtatCandidature(c.texte('etat')),
                          couleur: couleurStatut(c.texte('etat'))),
                    ],
                    onTap: () =>
                        context.ouvrir('${AppRoutes.recrutement}/fils/${c.id}'),
                  ),
                  const SizedBox(height: 8),
                ],
              ]),
          ],
          ...detailOffre(o),
        ];
      },
    );
  }
}
