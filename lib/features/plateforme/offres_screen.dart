import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/libelles.dart';
import '../../core/utils/montants.dart';
import '../../core/widgets/fichiers.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../auth/providers/session_provider.dart';
import 'clients_screen.dart';
import 'console_commun.dart';

const modulesOffre = [
  'finances', 'rapports', 'automatisations', 'multicampus', 'assistance' //
];

/// Offres, demandes reçues, devis et contrats.
class OffresConsoleScreen extends ConsumerStatefulWidget {
  final String? vue;
  const OffresConsoleScreen({super.key, this.vue});

  @override
  ConsumerState<OffresConsoleScreen> createState() =>
      _OffresConsoleScreenState();
}

class _OffresConsoleScreenState extends ConsumerState<OffresConsoleScreen> {
  late String _vue;

  bool get _facture {
    final p = ref.read(currentUserProvider).valueOrNull?.plateforme ?? {};
    return p.contains('proprietaire') || p.contains('facturation');
  }

  bool get _regle {
    final p = ref.read(currentUserProvider).valueOrNull?.plateforme ?? {};
    return p.contains('proprietaire') || p.contains('offres');
  }

  @override
  void initState() {
    super.initState();
    _vue = widget.vue ?? (_facture ? 'demandes' : 'offres');
  }

  @override
  Widget build(BuildContext context) => PageConsole(
        titre: t('Offres et contrats'),
        boutonFlottant: _vue == 'offres' && _regle
            ? FloatingActionButton.extended(
                onPressed: () => ouvrirOffre(context, null),
                icon: const Icon(Icons.add_rounded),
                label: Text(t('Offre')))
            : null,
        contenu: (context) => _liste(
            context,
            ChoixPastilles<String>(
              options: [
                if (_facture) ('demandes', t('Demandes')),
                if (_facture) ('devis', t('Devis')),
                if (_facture) ('contrats', t('Contrats')),
                ('offres', t('Offres')),
              ],
              valeur: _vue,
              onChange: (v) => setState(() => _vue = v),
            )),
      );

  Widget _liste(BuildContext context, Widget onglets) {
    final vue = _vue;
    final entete = [onglets, const SizedBox(height: 12)];
    return VueAsync(
      valeur: ref.watch(consoleListeProvider(vue)),
      reessayer: () => ref.invalidate(consoleListeProvider(vue)),
      contenu: (liste) => ListeDonnees<Fiche>(
        key: ValueKey(vue),
        cle: 'console-$vue',
        colonne: colonneConsole,
        elements: liste,
        entete: entete,
        texte: (f) =>
            '${f.texte('numero')} ${f.texte('nom')} ${f.texte('client.etablissement')} ${f.texte('client.email')}',
        filtres: [
          if (vue != 'offres')
            Filtre(
                'statut',
                t('État'),
                [
                  for (final s in switch (vue) {
                    'demandes' => [
                        'aConfirmer', 'confirmee', 'devisEnvoye', //
                        'acceptee', 'essai'
                      ],
                    'devis' => ['envoye', 'accepte', 'refuse', 'expire'],
                    _ => [
                        'enAttente', 'essai', 'actif', 'grace', //
                        'expire', 'resilie'
                      ],
                  })
                    (s, etatAffiche(s).$1),
                ],
                (f, v) => f.texte('statut') == v),
        ],
        vide: switch (vue) {
          'demandes' => EtatVide(
              icone: Icons.mark_email_unread_rounded,
              titre: t('Aucune demande'),
              message: t(
                  'Les demandes envoyées depuis la page des offres arrivent ici.')),
          'devis' => EtatVide(
              icone: Icons.request_quote_rounded, titre: t('Aucun devis')),
          'contrats' =>
            EtatVide(icone: Icons.handshake_rounded, titre: t('Aucun contrat')),
          _ => EtatVide(
              icone: Icons.sell_rounded,
              titre: t('Aucune offre'),
              message: t(
                  'Créez vos offres et fixez leurs prix. Ils ne sont visibles que dans la console et dans les devis.')),
        },
        ligne: (context, f) => switch (vue) {
          'demandes' => LigneDonnee(
              icone: Icons.apartment_rounded,
              titre: f.texte('client.etablissement'),
              detail: [
                libelleTypeDemande(f.texte('type')),
                tn(f.entier('etudiants'), '{n} étudiant', '{n} étudiants'),
                f.texte('client.ville'),
                jourTexte(f.date('creeLe')),
              ].where((x) => x.isNotEmpty).join(' · '),
              etiquettes: [EtiquetteEtat(f.texte('statut'))],
              onTap: () =>
                  context.ouvrir('${AppRoutes.consoleOffres}/demandes/${f.id}'),
            ),
          'devis' => LigneDonnee(
              icone: Icons.request_quote_rounded,
              titre:
                  '${f.texte('numero')} · ${f.texte('client.etablissement')}',
              detail: t('Valable jusqu\'au {date}',
                  {'date': jourTexte(f.date('valableJusquau'))}),
              valeur: montantTexte(f.entier('total'), f.texte('devise')),
              etiquettes: [EtiquetteEtat(f.texte('statut'))],
              onTap: () => context.ouvrir(
                  '${AppRoutes.consoleOffres}/demandes/${f.texte('demandeId')}'),
            ),
          'contrats' => LigneDonnee(
              icone: Icons.handshake_rounded,
              titre: f.texte('client.etablissement'),
              detail: [
                f.texte('offre.nom'),
                if (f.date('fin') != null)
                  t('jusqu\'au {date}', {'date': jourTexte(f.date('fin'))}),
              ].join(' · '),
              valeur: f.entier('montant') == 0
                  ? null
                  : montantTexte(f.entier('montant'), f.texte('devise')),
              etiquettes: [
                EtiquetteEtat(f.texte('statut')),
                if (f.texte('bonCommande.statut') == 'transmis')
                  Etiquette(t('Bon à vérifier'), couleur: AppColors.warning),
              ],
              onTap: () => context.ouvrir(
                  '${AppRoutes.consoleOffres}/demandes/${f.texte('demandeId')}'),
            ),
          _ => LigneDonnee(
              icone: Icons.sell_rounded,
              titre: f.texte('nom'),
              detail: [
                t('{n} mois', {'n': f.entier('tarif.dureeMois')}),
                tranchesTexte(f.sous('tarif')),
                t('version {n}', {'n': f.entier('version')}),
              ].join(' · '),
              etiquettes: [
                Etiquette(f.oui('publiee') ? t('Proposée') : t('Masquée'),
                    couleur: f.oui('publiee')
                        ? AppColors.success
                        : AppColors.textHint),
              ],
              onTap: _regle ? () => ouvrirOffre(context, f) : null,
            ),
        },
      ),
    );
  }
}

String libelleTypeDemande(String type) => switch (type) {
      'essai' => t('Essai'),
      'demonstration' => t('Démonstration'),
      _ => t('Devis'),
    };

/// « jusqu'à 500 : 60 000 MRU · au-delà : sur devis ».
String tranchesTexte(Fiche tarif) => [
      for (final x in tarif.fiches('tranches'))
        [
          x.entierOuNul('jusqua') == null
              ? t('au-delà')
              : t('jusqu\'à {n}', {'n': x.entier('jusqua')}),
          x.entierOuNul('prix') == null
              ? t('sur devis')
              : montantTexte(x.entier('prix'), tarif.texte('devise')),
        ].join(' : '),
    ].join(' · ');

/// Nombre de tranches saisissables. La dernière est ouverte.
const _tranches = 4;

/// Crée une offre, ou en publie une nouvelle version. Les devis et contrats
/// déjà émis gardent la version qu'ils ont figée.
Future<void> ouvrirOffre(BuildContext context, Fiche? o) {
  // Fixé à l'ouverture : renvoyer le formulaire ne crée pas une seconde offre.
  final id = o?.id ?? cleUnique();
  return ouvrirFormulaire(
    context,
    titre: o == null ? t('Nouvelle offre') : o.texte('nom'),
    message: o == null
        ? t('Laissez un prix vide pour une tranche sur devis.')
        : t('Une nouvelle version est créée. Les devis et contrats existants ne changent pas.'),
    champs: (v) {
      final devise = '${v['devise'] ?? o?.texte('tarif.devise') ?? 'MRU'}';
      final modules =
          (v['modules'] as Set<String>?) ?? {...?o?.textes('modules')};
      final tarifees = o?.fiches('tarif.tranches') ?? const <Fiche>[];
      return [
        ChampTexte('nom', t('Nom'), initiale: o?.texte('nom') ?? '', max: 60),
        ChampTexte('description', t('Description'),
            initiale: o?.texte('description') ?? '',
            max: 500,
            lignes: 3,
            requis: false),
        ChampPlusieurs('modules', t('Modules inclus'),
            requis: false,
            initiale: o?.textes('modules') ?? const [],
            options: [for (final m in modulesOffre) (m, libelleModule(m))]),
        ChampNombre('campusMax', t('Campus inclus'),
            initiale: o?.entier('quotas.campus') ?? 1, min: 1, max: 1000),
        ChampNombre('stockageMo', t('Stockage inclus (Mo)'),
            initiale: o?.entierOuNul('quotas.stockageMo') ?? 10000,
            min: 100,
            max: 10000000),
        ChampChoix('devise', t('Devise'),
            initiale: o?.texte('tarif.devise') ?? 'MRU',
            options: [for (final d in decimalesDevise.keys) (d, d)]),
        ChampNombre('dureeMois', t('Durée du contrat (mois)'),
            initiale: o?.entier('tarif.dureeMois') ?? 12, min: 1, max: 60),
        for (var i = 0; i < _tranches; i++) ...[
          if (i < _tranches - 1)
            ChampNombre('max$i',
                t('Tranche {n} : jusqu\'à combien d\'étudiants', {'n': i + 1}),
                requis: false,
                initiale: i < tarifees.length
                    ? tarifees[i].entierOuNul('jusqua')
                    : null,
                min: 1),
          ChampMontant(
              'prix$i',
              i < _tranches - 1
                  ? t('Prix de la tranche {n}', {'n': i + 1})
                  : t('Prix au-delà'),
              requis: false,
              devise: devise,
              initiale: _prix(tarifees, i)),
        ],
        for (final m in modulesOffre)
          if (!modules.contains(m))
            ChampMontant('option_$m',
                t('Prix en option : {module}', {'module': libelleModule(m)}),
                requis: false,
                devise: devise,
                initiale: o?.entierOuNul('tarif.optionsModules.$m')),
        ChampNombre('essaiJours', t('Durée d\'essai proposée (jours)'),
            initiale: o?.entier('essaiJours') ?? 0, max: 180),
        ChampNombre('graceJours', t('Délai de grâce (jours)'),
            initiale: o?.entier('graceJours') ?? 30, max: 180),
        ChampChoix('retard', t('En cas de retard de paiement'),
            initiale: o?.texte('retard') ?? 'continuite',
            options: [
              for (final r in ['continuite', 'lectureSeule'])
                (r, libelleRetard(r)),
            ]),
        ChampOui('renouvellementAuto',
            t('Préparer la facture de renouvellement 30 jours avant l\'échéance'),
            initiale: o?.oui('renouvellementAuto') ?? false),
        ChampOui('publiee', t('Proposer cette offre aux établissements'),
            initiale: o?.oui('publiee') ?? true),
        ChampNombre('ordre', t('Position dans la liste'),
            initiale: o?.entier('ordre') ?? 0, max: 100),
      ];
    },
    bouton: o == null ? t('Créer l\'offre') : t('Publier la version'),
    action: 'offre.enregistrer',
    donnees: (v) => {
      'offreId': id,
      for (final c in [
        'nom', 'description', 'campusMax', 'stockageMo', 'devise', //
        'dureeMois', 'essaiJours', 'graceJours', 'retard',
        'renouvellementAuto', 'publiee', 'ordre',
      ])
        c: v[c],
      'modules': [...v['modules']! as Set<String>],
      'tranches': [
        for (var i = 0; i < _tranches - 1; i++)
          if (v['max$i'] != null) {'jusqua': v['max$i'], 'prix': v['prix$i']},
        {'jusqua': null, 'prix': v['prix${_tranches - 1}']},
      ],
      'optionsModules': {
        for (final m in modulesOffre)
          if (v['option_$m'] != null &&
              !(v['modules']! as Set<String>).contains(m))
            m: v['option_$m'],
      },
    },
    succes: t('Offre enregistrée'),
  );
}

/// Prix d'une tranche : la dernière tranche enregistrée est toujours l'ouverte.
int? _prix(List<Fiche> tranches, int i) {
  if (i == _tranches - 1) {
    return tranches
        .where((x) => x.entierOuNul('jusqua') == null)
        .firstOrNull
        ?.entierOuNul('prix');
  }
  return i < tranches.length && tranches[i].entierOuNul('jusqua') != null
      ? tranches[i].entierOuNul('prix')
      : null;
}

/// Dossier commercial d'un client : demande, devis, contrat, facture.
class DemandeScreen extends ConsumerWidget {
  final String id;
  const DemandeScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageConsole(
        titre: t('Dossier commercial'),
        contenu: (context) => VueAsync(
          valeur: ref.watch(consoleFicheProvider('plateforme/v1/demandes/$id')),
          contenu: (d) => d == null
              ? EtatVide(
                  icone: Icons.search_off_rounded,
                  titre: t('Dossier introuvable'))
              : _Dossier(d),
        ),
      );
}

class _Dossier extends ConsumerWidget {
  final Fiche d;
  const _Dossier(this.d);

  Future<void> _devis(
      BuildContext context, WidgetRef ref, List<Fiche> offres) async {
    final parId = {for (final o in offres) o.id: o};
    await ouvrirFormulaire(
      context,
      titre: t('Préparer un devis'),
      message: t(
          'Le prix vient de l\'offre. Ajoutez une ligne pour un service ou une tranche sur devis.'),
      champs: (v) {
        final offre = parId['${v['offreId'] ?? d.texte('offreId')}'];
        final devise = offre?.texte('tarif.devise') ?? 'MRU';
        final inclus = offre?.textes('modules') ?? const [];
        return [
          ChampChoix('offreId', t('Offre'),
              initiale: parId.containsKey(d.texte('offreId'))
                  ? d.texte('offreId')
                  : null,
              options: [for (final o in offres) (o.id, o.texte('nom'))]),
          ChampNombre('etudiants', t('Étudiants prévus'),
              initiale: d.entier('etudiants'), min: 1),
          ChampPlusieurs('modules', t('Modules en option'),
              requis: false,
              options: [
                for (final m in modulesOffre)
                  if (!inclus.contains(m) &&
                      offre?.entierOuNul('tarif.optionsModules.$m') != null)
                    (m, libelleModule(m)),
              ]),
          ChampTexte('libelle', t('Ligne supplémentaire'),
              requis: false, max: 200),
          if ('${v['libelle'] ?? ''}'.trim().isNotEmpty) ...[
            ChampNombre('quantite', t('Quantité'), initiale: 1, min: 1),
            ChampMontant('prixUnitaire', t('Prix unitaire'), devise: devise),
          ],
          ChampChoix('demarrage', t('Ouverture de l\'espace'),
              initiale: d.texte('client.statutJuridique') == 'public'
                  ? 'bonCommande'
                  : 'paiement',
              options: [
                for (final x in ['paiement', 'bonCommande'])
                  (x, libelleDemarrage(x)),
              ]),
          ChampChoix('retard', t('En cas de retard de paiement'),
              initiale: offre?.texte('retard') ?? 'continuite',
              options: [
                for (final r in ['continuite', 'lectureSeule'])
                  (r, libelleRetard(r)),
              ]),
          ChampOui('depassementAutorise',
              t('Autoriser un dépassement du nombre d\'étudiants')),
          ChampNombre('validiteJours', t('Validité du devis (jours)'),
              initiale: 30, min: 1, max: 365),
          ChampNombre('echeanceJours', t('Délai de règlement (jours)'),
              initiale: 30, max: 365),
          ChampTexte('conditions', t('Conditions particulières'),
              requis: false, max: 5000, lignes: 4),
        ];
      },
      bouton: t('Envoyer le devis'),
      action: 'devis.creer',
      donnees: (v) => {
        'demandeId': d.id,
        for (final c in [
          'offreId', 'etudiants', 'demarrage', 'retard', //
          'depassementAutorise', 'validiteJours', 'echeanceJours', 'conditions',
        ])
          c: v[c],
        'modules': [...v['modules']! as Set<String>],
        'lignes': [
          if ('${v['libelle'] ?? ''}'.trim().isNotEmpty)
            {
              'libelle': '${v['libelle']}'.trim(),
              'quantite': v['quantite'] ?? 1,
              'prixUnitaire': v['prixUnitaire'],
            },
        ],
      },
      succes: t('Devis envoyé'),
    );
  }

  Future<void> _essai(BuildContext context, Fiche? offre) => ouvrirFormulaire(
        context,
        titre: t('Ouvrir un essai ?'),
        message: t(
            'Un espace est créé tout de suite, sans facture. À la fin, il passe en lecture seule.'),
        champs: (_) => [
          ChampNombre('jours', t('Durée (jours)'),
              initiale: switch (offre?.entier('essaiJours') ?? 0) {
                0 => 30,
                final n => n
              },
              min: 1,
              max: 180),
        ],
        bouton: t('Ouvrir l\'essai'),
        action: 'essai.ouvrir',
        donnees: (v) => {'demandeId': d.id, 'jours': v['jours']},
        succes: t('Espace d\'essai ouvert'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<Fiche> de(String c) => [
          for (final f in ref.watch(consoleListeProvider(c)).valueOrNull ??
              const <Fiche>[])
            if (f.texte('demandeId') == d.id) f,
        ];
    final offres =
        ref.watch(consoleListeProvider('offres')).valueOrNull ?? const [];
    final societe = ref
            .watch(consoleFicheProvider('plateforme/v1/parametres/societe'))
            .valueOrNull ??
        const Fiche('', {});
    final devis = de('devis');
    final contrats = de('contrats');
    final factures = de('factures');
    final confirme = d.texte('statut') != 'aConfirmer';
    final essai = d.texte('essaiContratId').isNotEmpty;
    return ListView(
      padding: margesPage(context, sousBarre: true, colonne: colonneConsole),
      children: [
        Text(d.texte('client.etablissement'),
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: context.textPrimaryColor)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          EtiquetteEtat(d.texte('statut')),
          Etiquette(libelleTypeDemande(d.texte('type')),
              couleur: context.accentFond),
          if (d.oui('demonstration')) const EtiquetteDemo(),
        ]),
        const SizedBox(height: 16),
        if (!confirme) ...[
          BandeauInfo(t(
              'Le contact n\'a pas encore confirmé son adresse avec le code reçu.')),
          const SizedBox(height: 14),
        ],
        DeuxColonnes(
          gauche: [
            CarteInfos(
              titre: t('Demande'),
              lignes: [
                (t('Contact'), d.texte('client.contact')),
                (t('Email'), d.texte('client.email')),
                (t('Téléphone'), d.texte('client.telephone')),
                (t('Ville'), d.texte('client.ville')),
                (t('Pays'), d.texte('client.pays')),
                (
                  t('Statut'),
                  d.texte('client.statutJuridique') == 'prive'
                      ? t('Établissement privé')
                      : t('Établissement public')
                ),
                (t('Étudiants prévus'), d.texte('etudiants')),
                (t('Campus'), d.texte('campus')),
                (t('Reçue le'), momentTexte(d.date('creeLe'))),
                (t('Message'), d.texte('message')),
              ],
              actions: [
                if (confirme)
                  FilledButton(
                      onPressed: offres.isEmpty
                          ? null
                          : () => _devis(context, ref, offres),
                      child: Text(devis.isEmpty
                          ? t('Préparer un devis')
                          : t('Nouveau devis'))),
                if (confirme && !essai && contrats.isEmpty)
                  OutlinedButton(
                      onPressed: () => _essai(
                          context,
                          offres
                              .where((o) => o.id == d.texte('offreId'))
                              .firstOrNull),
                      child: Text(t('Ouvrir un essai'))),
              ],
            ),
            CarteListe(
              titre: t('Devis'),
              vide: t('Aucun devis pour ce dossier.'),
              lignes: [
                for (final v in devis)
                  LigneDonnee(
                    icone: Icons.request_quote_rounded,
                    titre: v.texte('numero'),
                    detail: [
                      v.texte('offre.nom'),
                      tn(v.entier('quotas.etudiants'), '{n} étudiant',
                          '{n} étudiants'),
                      t('Valable jusqu\'au {date}',
                          {'date': jourTexte(v.date('valableJusquau'))}),
                    ].join(' · '),
                    valeur: montantTexte(v.entier('total'), v.texte('devise')),
                    etiquettes: [EtiquetteEtat(v.texte('statut'))],
                    action: Builder(
                      builder: (b) => IconButton(
                        tooltip: t('Télécharger le PDF'),
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        onPressed: () =>
                            partagerPiece(b, pieceDevis(v, societe)),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          droite: [
            for (final c in contrats) ...[
              CarteContrat(c, gere: true),
              if (c.champ('bonCommande') is Map) _Bon(c),
            ],
            if (contrats.isEmpty)
              CarteListe(
                  titre: t('Contrat'),
                  vide:
                      t('Il apparaît quand l\'établissement accepte un devis.'),
                  lignes: const []),
            CarteListe(
              titre: t('Factures'),
              vide: t('Aucune facture.'),
              lignes: [for (final f in factures) LigneFacture(f)],
            ),
            for (final c in contrats)
              if (c.texte('institutionId').isNotEmpty)
                LigneDonnee(
                  icone: Icons.apartment_rounded,
                  titre: t('Espace de l\'établissement'),
                  detail: c.texte('client.etablissement'),
                  onTap: () => context.ouvrir(
                      '${AppRoutes.consoleEtablissements}/${c.texte('institutionId')}'),
                ),
          ],
        ),
      ],
    );
  }
}

/// Bon de commande transmis par un établissement public.
class _Bon extends ConsumerWidget {
  final Fiche c;
  const _Bon(this.c);

  Future<void> _traiter(BuildContext context, bool accepte) => ouvrirFormulaire(
        context,
        titre: accepte
            ? t('Valider ce bon de commande ?')
            : t('Rejeter ce bon de commande ?'),
        message: accepte
            ? c.texte('demarrage') == 'bonCommande' &&
                    c.texte('statut') == 'enAttente'
                ? t('L\'espace de l\'établissement s\'ouvre. La facture reste à régler : aucun encaissement n\'est enregistré.')
                : t('Son numéro est ajouté à la facture. Aucun encaissement n\'est enregistré.')
            : null,
        champs: (_) => [
          if (!accepte) ChampTexte('motif', t('Motif du rejet'), max: 500),
        ],
        bouton: accepte ? t('Valider') : t('Rejeter'),
        danger: !accepte,
        action: 'bon.traiter',
        donnees: (v) =>
            {'contratId': c.id, 'accepte': accepte, 'motif': v['motif']},
        succes: accepte ? t('Bon de commande validé') : t('Bon rejeté'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statut = c.texte('bonCommande.statut');
    return CarteInfos(
      titre: t('Bon de commande'),
      lignes: [
        (t('Numéro'), c.texte('bonCommande.numero')),
        (t('Date'), jourTexte(c.date('bonCommande.date'))),
        (t('État'), etatAffiche(statut).$1),
        (t('Motif'), c.texte('bonCommande.motif')),
      ],
      actions: [
        OutlinedButton.icon(
          onPressed: () => ouvrirLien(context, () async {
            final b = ref.read(backendProvider);
            final r = await appelerServeur(
                context, ref, 'justificatif.ouvrir', {'contratId': c.id});
            return b.lien('${r['billet']}');
          }),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(t('Ouvrir le document')),
        ),
        if (statut == 'transmis') ...[
          FilledButton(
              onPressed: () => _traiter(context, true),
              child: Text(t('Valider'))),
          OutlinedButton(
              onPressed: () => _traiter(context, false),
              child: Text(t('Rejeter'))),
        ],
      ],
    );
  }
}
