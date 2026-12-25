import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'champs_reseau.dart';
import 'commun.dart';
import 'disponibilites.dart';

/// Profil professionnel et accords de l'enseignant. Être alerté, être gardé en
/// favori et montrer ce qu'on a lu sont trois choix séparés.
Future<void> modifierProfil(
    BuildContext context, WidgetRef ref, Fiche p) async {
  final r = await agir(context, ref, 'disponibilite.apercu', const {});
  if (r == null || !context.mounted) return;
  final autres = [
    for (final e in Fiche.liste(r['etablissements'])) (e.id, e.texte('nom')),
  ];
  await ouvrirFormulaire(
    context,
    titre: t('Profil et alertes'),
    message: t(
        'Ce profil vous suit d\'un établissement à l\'autre. Il n\'est montré à personne tant que vous ne publiez pas une disponibilité.'),
    champs: (v) => [
      ChampOui('alertes', t('Recevoir les offres de mes disciplines'),
          initiale: p.oui('alertes')),
      champDisciplines('disciplines', t('Disciplines'), p.textes('disciplines'),
          requis: v['alertes'] == true),
      if (v['alertes'] == true) ...[
        ChampChoix('mode', t('Rythme des alertes'),
            initiale: p.texte('mode'),
            options: [
              ('immediat', t('Dès la publication')),
              ('resume', t('Un résumé par jour')),
            ]),
        if (autres.isNotEmpty)
          ChampPlusieurs('exclus', t('Aucune alerte de'),
              requis: false, initiale: p.textes('exclus'), options: autres),
      ],
      ChampTexte('matieres', t('Matières'),
          requis: false,
          max: 400,
          initiale: p.textes('matieres').join(', '),
          aide: t('Séparées par des virgules.')),
      ...champsEnseignement(p),
      ChampTexte('villes', t('Autres villes possibles'),
          requis: false,
          max: 200,
          initiale: p.textes('villes').join(', '),
          aide: t('Séparées par des virgules.')),
      ChampNombre('hebdo', t('Heures par semaine au plus'),
          requis: false,
          max: 60,
          initiale:
              p.entier('hebdoMax') == 0 ? null : p.entier('hebdoMax') ~/ 60),
      ChampNombre('trajet', t('Trajet entre deux établissements, en minutes'),
          initiale: p.entier('trajetMinutes'),
          max: 240,
          aide:
              t('Un créneau trop proche d\'un autre cours vous sera signalé.')),
      champFuseau(p.texte('fuseau')),
      ChampTexte('presentation', t('Présentation'),
          requis: false,
          lignes: 4,
          max: 600,
          initiale: p.texte('presentation')),
      ChampOui('favori', t('Accepter d\'être gardé en favori'),
          initiale: p.oui('favori'),
          aide: t(
              'Un établissement avec qui vous avez échangé pourra vous recontacter.')),
      ChampOui('accuses', t('Montrer que j\'ai lu les messages'),
          initiale: p.oui('accuses')),
    ],
    bouton: t('Enregistrer'),
    action: 'reseau.profil',
    donnees: (v) => {
      'alertes': v['alertes'],
      'mode': v['mode'] ?? p.texte('mode'),
      'exclus': [...(v['exclus'] as Iterable?) ?? p.textes('exclus')],
      'disciplines': v['disciplines'],
      'matieres': lignesSaisies(v['matieres']),
      'villes': lignesSaisies(v['villes']),
      for (final c in ['niveaux', 'modalites', 'langues'])
        c: [...v[c]! as Iterable],
      'ville': v['ville'],
      'hebdoMax': ((v['hebdo'] as int?) ?? 0) * 60,
      'trajetMinutes': v['trajet'] ?? 0,
      'fuseau': v['fuseau'],
      'presentation': v['presentation'],
      'favori': v['favori'],
      'accuses': v['accuses'],
    },
    succes: t('Profil enregistré'),
  );
}

class ProfilReseauScreen extends ConsumerWidget {
  const ProfilReseauScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageDetail(
        titre: t('Profil et alertes'),
        accueil: AppRoutes.opportunites,
        valeur: ref.watch(profilReseauProvider),
        reessayer: () => ref.invalidate(profilReseauProvider),
        absent: t('Ouvrez d\'abord votre espace Opportunités.'),
        contenu: (p) => [
          CarteInfos(
            titre: t('Alertes'),
            lignes: [
              (
                t('Offres de mes disciplines'),
                !p.oui('alertes')
                    ? t('Désactivées')
                    : p.texte('mode') == 'resume'
                        ? t('Un résumé par jour')
                        : t('Dès la publication')
              ),
              (
                t('Favori des établissements'),
                p.oui('favori') ? t('Accepté') : t('Refusé')
              ),
              (
                t('Accusés de lecture'),
                p.oui('accuses') ? t('Visibles') : t('Masqués')
              ),
            ],
            actions: [
              FilledButton.icon(
                  onPressed: () => modifierProfil(context, ref, p),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: Text(t('Modifier'))),
            ],
          ),
          CarteInfos(titre: t('Profil professionnel'), lignes: [
            (t('Disciplines'), nomsDisciplines(p)),
            (t('Matières'), p.textes('matieres').join(', ')),
            (t('Niveaux'), p.textes('niveaux').map(libelleNiveau).join(', ')),
            (
              t('Façon d\'enseigner'),
              p.textes('modalites').map(libelleModalite).join(', ')
            ),
            (t('Langues'), p.textes('langues').map(libelleLangue).join(', ')),
            (
              t('Villes'),
              [p.texte('ville'), ...p.textes('villes')]
                  .where((x) => x.isNotEmpty)
                  .join(', ')
            ),
            (
              t('Heures par semaine au plus'),
              p.entier('hebdoMax') == 0 ? '' : dureeTexte(p.entier('hebdoMax'))
            ),
            (
              t('Trajet entre deux établissements'),
              p.entier('trajetMinutes') == 0
                  ? ''
                  : dureeTexte(p.entier('trajetMinutes'))
            ),
            (t('Fuseau horaire'), heureDe(p.texte('fuseau'))),
            (t('Présentation'), p.texte('presentation')),
          ]),
          if (!p.oui('verifie'))
            BandeauInfo(t(
                'Vous n\'êtes plus rattaché à un établissement : vos annonces sont en pause et vous ne voyez plus les offres.')),
        ],
      );
}
