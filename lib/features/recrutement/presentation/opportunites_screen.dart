import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'commun.dart';
import 'disponibilites.dart';
import 'fils.dart';
import 'missions.dart';
import 'offre_widgets.dart';
import 'profil_reseau_screen.dart';

/// Espace de l'enseignant : ce qu'il propose, ce qu'on lui propose, et ses
/// échanges. [vue] choisit l'onglet ouvert.
class OpportunitesScreen extends ConsumerWidget {
  final String? vue;
  const OpportunitesScreen({super.key, this.vue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profil = ref.watch(profilReseauProvider);
    final p = profil.valueOrNull;
    if (p == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar:
            barreApp(t('Opportunités'), accueil: AppRoutes.dashboardEnseignant),
        body: VueAsync(
          valeur: profil,
          reessayer: () => ref.invalidate(profilReseauProvider),
          contenu: (_) => const _Bienvenue(),
        ),
      );
    }
    final onglets = <(String, String, Widget)>[
      ('disponibilites', t('Mes disponibilités'), const OngletDisponibilites()),
      ('offres', t('Offres'), const _OngletOffres()),
      ('candidatures', t('Mes candidatures'), const _OngletCandidatures()),
      ('discussions', t('Discussions'), const OngletFils()),
      ('missions', t('Missions'), const OngletMissions()),
    ];
    return OngletsReseau(
      titre: t('Opportunités'),
      accueil: AppRoutes.dashboardEnseignant,
      vue: vue,
      onglets: onglets,
      actions: [
        PopupMenuButton<String>(
          tooltip: t('Mon espace'),
          icon: const Icon(Icons.manage_accounts_outlined),
          onSelected: (r) => context.ouvrir('${AppRoutes.opportunites}/$r'),
          itemBuilder: (_) => [
            for (final (route, icone, texte) in [
              ('profil', Icons.badge_outlined, t('Profil et alertes')),
              ('cv', Icons.description_outlined, t('Mes CV')),
              ('agenda', Icons.calendar_month_rounded, t('Mon agenda privé')),
              ('heures', Icons.timer_outlined, t('Heures de vacation')),
            ])
              PopupMenuItem(
                value: route,
                child: Row(children: [
                  Icon(icone, size: 20),
                  const SizedBox(width: 12),
                  Flexible(child: Text(texte)),
                ]),
              ),
          ],
        ),
      ],
    );
  }
}

/// Onglets d'un espace du réseau, l'adresse choisissant celui qui s'ouvre.
class OngletsReseau extends StatelessWidget {
  final String titre, accueil;
  final String? vue;
  final List<(String, String, Widget)> onglets;
  final List<Widget> actions;
  const OngletsReseau(
      {super.key,
      required this.titre,
      required this.accueil,
      required this.onglets,
      this.vue,
      this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final rang = onglets.indexWhere((o) => o.$1 == vue);
    return DefaultTabController(
      key: ValueKey('$vue ${onglets.length}'),
      length: onglets.length,
      initialIndex: rang < 0 ? 0 : rang,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: barreApp(titre, accueil: accueil, actions: actions),
        body: Column(children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.center,
            tabs: [for (final o in onglets) Tab(text: o.$2)],
          ),
          Expanded(
              child: TabBarView(children: [for (final o in onglets) o.$3])),
        ]),
      ),
    );
  }
}

class _Bienvenue extends ConsumerWidget {
  const _Bienvenue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(etatReseauProvider);
    return VueAsync(
      valeur: etat,
      reessayer: () => ref.invalidate(etatReseauProvider),
      contenu: (e) => ListView(
        padding: margesPage(context, haut: 24),
        children: [
          Icon(Icons.handshake_outlined, size: 56, color: context.accent),
          const SizedBox(height: 14),
          Text(t('Proposez vos heures libres à d\'autres établissements'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 14),
          CarteInfos(lignes: [
            (
              t('Vous choisissez'),
              t('Rien n\'est visible avant que vous ne publiiez une disponibilité, et vous désignez qui la reçoit.')
            ),
            (
              t('C\'est privé'),
              t('Vos emplois du temps, vos autres missions et vos recherches ne sont montrés à aucun établissement.')
            ),
            (t('C\'est gratuit'), t('Aucun paiement, aucune commission.')),
          ]),
          const SizedBox(height: 18),
          if (e.oui('actif'))
            Center(
              child: BoutonAction(
                  t('Commencer'), () => agir(context, ref, 'reseau.ouvrir'),
                  icone: Icons.arrow_forward_rounded, principal: true),
            )
          else
            BandeauInfo(t(
                'Les opportunités ne sont pas encore ouvertes. Vous pourrez commencer dès leur lancement.')),
        ],
      ),
    );
  }
}

class _OngletOffres extends ConsumerStatefulWidget {
  const _OngletOffres();

  @override
  ConsumerState<_OngletOffres> createState() => _OngletOffresState();
}

class _OngletOffresState extends ConsumerState<_OngletOffres> {
  bool _toutes = false;

  @override
  Widget build(BuildContext context) {
    final p =
        ref.watch(profilReseauProvider).valueOrNull ?? const Fiche('', {});
    final marques = ref.watch(marquesProvider);
    final sansDiscipline = p.textes('cles').isEmpty;
    final toutes = _toutes || sansDiscipline;
    final maintenant = DateTime.now();
    String marque(Fiche o) => marques[o.id]?.texte('marque') ?? '';
    return ListeOnglet(
      liste: toutes ? ListeReseau.offres : ListeReseau.offresDomaine,
      cle: 'offres-enseignant',
      texte: texteOffre,
      garder: (l) =>
          l.where((o) => o.date('limite')?.isAfter(maintenant) ?? true),
      ligne: (context, o) => LigneOffre(o,
          marque: marque(o),
          onTap: () =>
              context.ouvrir('${AppRoutes.opportunites}/offres/${o.id}')),
      filtres: [
        Filtre(
            'marque',
            t('Mon choix'),
            [
              ('sauvegardee', t('Sauvegardées')),
              ('ouvertes', t('Sans les écartées')),
            ],
            (o, v) =>
                v == 'ouvertes' ? marque(o) != 'refusee' : marque(o) == v),
        Filtre(
            'type',
            t('Type'),
            [
              for (final x in typesOffre) (x, libelleTypeOffre(x)),
            ],
            (o, v) => o.texte('type') == v),
        Filtre(
            'modalite',
            t('Façon d\'enseigner'),
            [
              for (final m in modalites) (m, libelleModalite(m)),
            ],
            (o, v) => o.texte('modalite') == v),
      ],
      entete: [
        if (sansDiscipline) ...[
          BandeauInfo(t(
              'Choisissez vos disciplines pour voir d\'abord les offres qui vous concernent et recevoir les alertes.')),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BoutonAction(t('Choisir mes disciplines'),
                () => modifierProfil(context, ref, p),
                icone: Icons.tune_rounded),
          ),
        ] else
          Wrap(spacing: 8, runSpacing: 4, children: [
            ChoiceChip(
                label: Text(t('Mes disciplines')),
                selected: !toutes,
                onSelected: (_) => setState(() => _toutes = false)),
            ChoiceChip(
                label: Text(t('Toutes les offres')),
                selected: toutes,
                onSelected: (_) => setState(() => _toutes = true)),
          ]),
        const SizedBox(height: 14),
      ],
      vide: EtatVide(
        icone: Icons.work_outline_rounded,
        titre: t('Aucune offre pour le moment'),
        message: p.oui('alertes')
            ? t('Vous serez prévenu dès qu\'une offre de vos disciplines sera publiée.')
            : t('Activez les alertes dans « Profil et alertes » pour être prévenu des prochaines.'),
      ),
    );
  }
}

class _OngletCandidatures extends StatelessWidget {
  const _OngletCandidatures();

  @override
  Widget build(BuildContext context) => ListeOnglet(
        liste: ListeReseau.mesCandidatures,
        cle: 'mes-candidatures',
        garder: (l) => l.where((c) => c.texte('offreId').isNotEmpty),
        texte: (c) => c.texte('titre'),
        ligne: (context, c) => LigneDonnee(
          icone: Icons.send_rounded,
          titre: c.texte('titre'),
          detail: [
            libelleGenre(c, Cote.enseignant),
            jourOu(c.date('majLe')),
          ].join(' · '),
          etiquettes: [
            Etiquette(libelleEtatCandidature(c.texte('etat')),
                couleur: couleurStatut(c.texte('etat'))),
          ],
          onTap: () => context.ouvrir('${AppRoutes.opportunites}/fils/${c.id}'),
        ),
        filtres: [
          Filtre(
              'etat',
              t('Étape'),
              [
                for (final e in [
                  'envoyee', 'discussion', 'entretien', 'proposition', //
                  'confirmee', 'refusee', 'retiree',
                ])
                  (e, libelleEtatCandidature(e)),
              ],
              (c, v) => c.texte('etat') == v),
        ],
        vide: EtatVide(
          icone: Icons.send_outlined,
          titre: t('Aucune candidature'),
          message:
              t('Vos réponses aux offres et leur avancement apparaîtront ici.'),
        ),
      );
}
