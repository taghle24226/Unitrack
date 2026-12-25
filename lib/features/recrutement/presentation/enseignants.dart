import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../application/recrutement_providers.dart';
import '../domain/disciplines.dart';
import '../domain/reseau.dart';
import 'commun.dart';

// Enseignants qui ont choisi de se montrer à cet établissement.

/// Écrit à un enseignant disponible ou à un favori. Il accepte avant tout
/// échange ; son adresse n'est pas communiquée.
Future<void> contacterEnseignant(BuildContext context, WidgetRef ref,
    {required String nom,
    String? disponibiliteId,
    String? favoriId,
    List<Fiche> offres = const []}) async {
  final cle = nouvelleCle();
  final r = await ouvrirFormulaire(
    context,
    titre: t('Contacter {nom}', {'nom': nom}),
    message: t(
        'La discussion s\'ouvre dès que cette personne accepte votre demande.'),
    champs: (_) => [
      if (offres.isNotEmpty)
        ChampChoix('offreId', t('Pour quelle offre'),
            requis: false,
            initiale: offres.first.id,
            options: [
              ('', t('Aucune en particulier')),
              for (final o in offres) (o.id, o.texte('matiere')),
            ]),
      ChampTexte('message', t('Premier message'), lignes: 4, max: 2000),
    ],
    bouton: t('Envoyer la demande'),
    action: 'recrutement.contacter',
    donnees: (v) => {
      if (disponibiliteId != null) 'disponibiliteId': disponibiliteId,
      if (favoriId != null) 'favoriId': favoriId,
      if ('${v['offreId'] ?? ''}'.isNotEmpty) 'offreId': v['offreId'],
      'message': v['message'],
      'cle': cle,
    },
  );
  final fil = '${r?['filId'] ?? ''}';
  if (fil.isNotEmpty && context.mounted) {
    context.ouvrir('${AppRoutes.recrutement}/fils/$fil');
  }
}

class OngletEnseignants extends ConsumerWidget {
  const OngletEnseignants({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacte = peutIci(ref, 'recrutement.repondre');
    final favoris = contacte
        ? ref
                .watch(listeReseauProvider(ListeReseau.favoris))
                .valueOrNull
                ?.elements ??
            const <Fiche>[]
        : const <Fiche>[];
    final maintenant = DateTime.now();
    return ListeOnglet(
      liste: ListeReseau.enseignants,
      cle: 'enseignants-disponibles',
      garder: (l) =>
          l.where((f) => f.date('expireLe')?.isAfter(maintenant) ?? true),
      texte: (f) => [
        f.texte('nom'),
        f.texte('ville'),
        nomsDisciplines(f),
        ...f.textes('matieres'),
      ].join(' '),
      filtres: [
        Filtre(
            'domaine',
            t('Domaine'),
            [
              for (final d in disciplines)
                if (d.estDomaine) (d.id, d.nom),
            ],
            (f, v) => f
                .textes('disciplines')
                .any((x) => x == v || x.startsWith('$v.'))),
        Filtre(
            'jour',
            t('Jour'),
            [
              for (var j = 0; j < 7; j++) ('$j', nomJour(j)),
            ],
            (f, v) => f.fiches('libres').any((s) => s.texte('jour') == v)),
        Filtre(
            'modalite',
            t('Façon d\'enseigner'),
            [
              for (final m in modalites) (m, libelleModalite(m)),
            ],
            (f, v) =>
                f.textes('modalites').isEmpty ||
                f.textes('modalites').contains(v)),
      ],
      entete: [
        if (favoris.isNotEmpty) ...[
          TitreSection(t('Vacataires favoris')),
          const SizedBox(height: 8),
          for (final f in favoris) ...[
            LigneDonnee(
              icone: Icons.star_rounded,
              titre: f.texte('nom'),
              detail: [
                nomsDisciplines(f),
                if (f.texte('ville').isNotEmpty) f.texte('ville'),
              ].join(' · '),
              action: TextButton(
                  onPressed: () => contacterEnseignant(context, ref,
                      nom: f.texte('nom'), favoriId: f.id),
                  child: Text(t('Contacter'))),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          TitreSection(t('Enseignants disponibles')),
          const SizedBox(height: 8),
        ],
      ],
      ligne: (context, f) => LigneDonnee(
        avatar: Avatar(f.texte('nom')),
        titre: f.texte('nom'),
        detail: [
          nomsDisciplines(f),
          if (f.texte('ville').isNotEmpty) f.texte('ville'),
          f.fiches('libres').isEmpty
              ? t('Tous les créneaux sont pris.')
              : f
                  .fiches('libres')
                  .take(2)
                  .map((s) => texteSegment(s.donnees, f))
                  .join(', '),
        ].join(' · '),
        onTap: () =>
            context.ouvrir('${AppRoutes.recrutement}/enseignants/${f.id}'),
      ),
      vide: EtatVide(
        icone: Icons.person_search_rounded,
        titre: t('Aucun enseignant disponible'),
        message: t(
            'Les enseignants qui vous proposent leurs heures apparaîtront ici. Vous pouvez aussi publier une offre.'),
      ),
    );
  }
}

/// Fiche volontaire d'un enseignant, relue sur le serveur : une vieille alerte
/// montre l'état d'aujourd'hui.
class EnseignantScreen extends ConsumerWidget {
  final String id;
  const EnseignantScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(detailEnseignantProvider(id));
    return PageDetail(
      titre: valeur.valueOrNull?.texte('fiche.nom').isNotEmpty ?? false
          ? valeur.valueOrNull!.texte('fiche.nom')
          : t('Enseignant disponible'),
      accueil: AppRoutes.recrutement,
      valeur: valeur,
      reessayer: () => ref.invalidate(detailEnseignantProvider(id)),
      absent: t('Cette disponibilité n\'est plus proposée.'),
      contenu: (r) {
        if (r.champ('fiche') is! Map) {
          return [
            EtatVide(
                icone: Icons.event_busy_rounded,
                titre: t('Cette disponibilité n\'est plus proposée.'),
                message: t(
                    'L\'enseignant l\'a retirée, mise en pause, ou elle a expiré.')),
          ];
        }
        final f = r.sous('fiche'), offres = r.fiches('offres');
        return [
          CarteInfos(
            titre: t('Profil proposé'),
            lignes: [
              (t('Disciplines'), nomsDisciplines(f)),
              (t('Matières'), f.textes('matieres').join(', ')),
              (t('Niveaux'), f.textes('niveaux').map(libelleNiveau).join(', ')),
              (
                t('Façon d\'enseigner'),
                f.textes('modalites').map(libelleModalite).join(', ')
              ),
              (t('Langues'), f.textes('langues').map(libelleLangue).join(', ')),
              (t('Ville'), f.texte('ville')),
              (
                t('Heures par semaine au plus'),
                f.entier('hebdoMax') == 0
                    ? ''
                    : dureeTexte(f.entier('hebdoMax'))
              ),
              (t('Établissement actuel'), f.textes('origines').join(', ')),
            ],
            actions: [
              if (peutIci(ref, 'recrutement.repondre'))
                FilledButton.icon(
                    onPressed: () => contacterEnseignant(context, ref,
                        nom: f.texte('nom'),
                        disponibiliteId: id,
                        offres: offres),
                    icon: const Icon(Icons.forum_rounded, size: 18),
                    label: Text(t('Contacter'))),
            ],
          ),
          CarteInfos(
              titre: t('Créneaux libres'),
              lignes: lignesHoraires(f, restants: true)),
          if (f.texte('presentation').isNotEmpty)
            Carte(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitreSection(t('Présentation')),
                    const SizedBox(height: 8),
                    TexteLibre(f.texte('presentation')),
                  ]),
            ),
          for (final o in offres)
            CarteCorrespondance(o,
                titre: t('Pour votre offre « {titre} »',
                    {'titre': o.texte('matiere')}),
                fuseau: r.texte('fuseau')),
          Text(
              t('Aucun classement : ces rapprochements montrent seulement ce qui correspond. La décision vous revient.'),
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
        ];
      },
    );
  }
}
