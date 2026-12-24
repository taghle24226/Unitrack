import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/utils/montants.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/logo.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../auth/providers/session_provider.dart';
import '../../plateforme/console_commun.dart' show cleUnique;
import 'demandes_screens.dart';
import 'dossiers.dart';

/// Échéances mensuelles égales. La dernière absorbe le reste de la division :
/// le total est toujours exact.
List<({DateTime date, int montant})> echeancier(
    int total, int nombre, DateTime premiere) {
  final part = total ~/ nombre;
  return [
    for (var i = 0; i < nombre; i++)
      (
        date: _mois(premiere, i),
        montant: i == nombre - 1 ? total - part * (nombre - 1) : part,
      ),
  ];
}

/// Même jour du mois suivant, ou son dernier jour : le 31 janvier donne le
/// 28 février, pas le 3 mars.
DateTime _mois(DateTime d, int plus) {
  final dernier = DateTime(d.year, d.month + plus + 1, 0).day;
  return DateTime(d.year, d.month + plus, d.day > dernier ? dernier : d.day);
}

/// Frais de scolarité de l'établissement. Module facultatif : l'agent y
/// constate ce que l'établissement a reçu. Aucun paiement ne passe par
/// UniTrack, qui n'y prend aucune commission.
class FraisScreen extends ConsumerStatefulWidget {
  const FraisScreen({super.key});

  @override
  ConsumerState<FraisScreen> createState() => _FraisScreenState();
}

class _FraisScreenState extends ConsumerState<FraisScreen> {
  String _vue = 'frais';

  String get _devise =>
      ref.read(etablissementProvider).valueOrNull?.devise ?? 'MRU';
  String get _nomEtab => ref.read(etablissementProvider).valueOrNull?.nom ?? '';

  Future<void> _creer(List<Fiche> inscrits) {
    final cle = cleUnique();
    final actifs = [
      for (final i in inscrits)
        if (i.texte('statut') == 'active') i,
    ];
    final promos = {for (final i in actifs) i.texte('promoId')}.toList()
      ..sort();
    List<Fiche> vises(Valeurs v) => [
          for (final i in actifs)
            if (i.texte('promoId') == v['promo'] &&
                ('${v['groupe'] ?? ''}'.trim().isEmpty ||
                    i.texte('groupe') == '${v['groupe']}'.trim()))
              i,
        ];
    List<({DateTime date, int montant})> plan(Valeurs v) {
      final total = v['total'], n = v['nombre'], d = v['date'];
      return total is int && n is int && n > 0 && d is String
          ? echeancier(total, n, DateTime.parse(d))
          : const [];
    }

    return ouvrirFormulaire(
      context,
      titre: t('Créer un échéancier'),
      champs: (_) => [
        ChampChoix('promo', t('Promotion'),
            options: [for (final p in promos) (p, p.replaceAll('_', ' '))]),
        ChampTexte('groupe', t('Groupe'), requis: false, max: 40),
        ChampTexte('libelle', t('Libellé'),
            initiale: t('Frais de scolarité'), max: 120),
        ChampMontant('total', t('Montant par étudiant'), devise: _devise),
        ChampNombre('nombre', t('Nombre d\'échéances'),
            initiale: 3, min: 1, max: 24),
        ChampDate('date', t('Première échéance')),
      ],
      apercu: (context, v) {
        final l = plan(v), n = vises(v).length;
        if (l.isEmpty) return const SizedBox.shrink();
        return BandeauInfo([
          tn(n, '{n} étudiant concerné', '{n} étudiants concernés'),
          for (final e in l)
            '${dateCourte(e.date)} : ${montantTexte(e.montant, _devise)}',
        ].join('\n'));
      },
      bouton: t('Créer'),
      action: 'frais.creer',
      donnees: (v) => {
        'cle': cle,
        'libelle': v['libelle'],
        'matricules': [for (final i in vises(v)) i.id],
        'echeances': [
          for (final e in plan(v))
            {'date': jourIso(e.date), 'montant': e.montant},
        ],
      },
      succes: t('Échéancier créé'),
    );
  }

  Future<void> _encaisser(Fiche f) {
    final cle = cleUnique();
    return ouvrirFormulaire(
      context,
      titre: t('Enregistrer un encaissement'),
      message: t(
          'Notez ce que l\'établissement a reçu à sa caisse ou sur son compte.'),
      champs: (_) => [
        ChampMontant('montant', t('Montant reçu'),
            devise: f.texte('devise'), initiale: f.entier('solde')),
        ChampChoix('moyen', t('Moyen'), initiale: 'especes', options: [
          for (final m in ['especes', 'virement', 'cheque'])
            (m, libelleMoyenFrais(m)),
        ]),
        ChampTexte('reference', t('Référence'), requis: false, max: 80),
      ],
      bouton: t('Enregistrer'),
      action: 'frais.encaisser',
      donnees: (v) => {'cle': cle, 'fraisId': f.id, ...v},
      succes: t('Encaissement enregistré'),
    );
  }

  Future<void> _remise(Fiche f) => ouvrirFormulaire(
        context,
        titre: t('Accorder une bourse ou une remise'),
        champs: (_) => [
          ChampChoix('nature', t('Nature'), initiale: 'bourse', options: [
            ('bourse', t('Bourse')),
            ('remise', t('Remise')),
          ]),
          ChampMontant('montant', t('Montant'), devise: f.texte('devise')),
          ChampTexte('motif', t('Motif'), max: 300),
        ],
        bouton: t('Accorder'),
        action: 'frais.remise',
        donnees: (v) => {'fraisId': f.id, ...v},
        succes: t('Remise enregistrée'),
      );

  Future<void> _annuler(Fiche e) => ouvrirFormulaire(
        context,
        titre: t('Annuler cet encaissement ?'),
        message: t('Il reste visible, avec votre motif. Le solde est rétabli.'),
        champs: (_) => [ChampTexte('motif', t('Motif'), max: 300)],
        bouton: t('Annuler l\'encaissement'),
        danger: true,
        action: 'frais.annuler',
        donnees: (v) => {'encaissementId': e.id, 'motif': v['motif']},
        succes: t('Encaissement annulé'),
      );

  Future<void> _cloturer() => ouvrirFormulaire(
        context,
        titre: t('Clôturer une journée'),
        message: t(
            'Après la clôture, les encaissements de ce jour ne changent plus.'),
        champs: (_) => [
          ChampDate('jour', t('Jour'), initiale: jourIso(DateTime.now())),
        ],
        bouton: t('Clôturer'),
        action: 'frais.cloturer',
        donnees: (v) => v,
        succes: t('Journée clôturée'),
      );

  void _detail(Fiche f, bool gere) => ouvrirDossier(context, [
        DetailFrais(f, actions: [
          if (gere && f.entier('solde') > 0) ...[
            FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                  _encaisser(f);
                },
                child: Text(t('Encaisser'))),
            OutlinedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _remise(f);
                },
                child: Text(t('Bourse ou remise'))),
          ],
        ]),
      ]);

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final gere = user?.peut('finances.gerer') ?? false;
    final vue = _vue;
    final liste = ref.watch(dossiersEtabProvider(tous(vue)));
    final inscrits =
        ref.watch(dossiersEtabProvider(tous('inscriptions'))).valueOrNull ??
            const [];
    return PageListe(
      titre: t('Frais de scolarité'),
      accueil: AppRoutes.dashboardScolarite,
      actions: [
        BoutonExport(
          nom: vue,
          colonnes: vue == 'frais'
              ? [
                  t('Matricule'), t('Étudiant'), t('Promotion'),
                  t('Libellé'), //
                  t('Total'), t('Remise'), t('Réglé'), t('Solde'), t('Devise'),
                ]
              : vue == 'encaissements'
                  ? [
                      t('Reçu'), t('Étudiant'), t('Date'), t('Moyen'), //
                      t('Référence'), t('Montant'), t('Devise'), t('État'),
                    ]
                  : [t('Jour'), t('Nombre'), t('Total'), t('Devise')],
          lignes: () => [
            for (final f in liste.valueOrNull ?? const <Fiche>[])
              if (vue == 'frais')
                [
                  f.texte('matricule'), f.texte('nom'), //
                  f.texte('promoId').replaceAll('_', ' '), f.texte('libelle'),
                  for (final c in ['total', 'remise', 'paye', 'solde'])
                    montantSaisie(f.entier(c), f.texte('devise')),
                  f.texte('devise'),
                ]
              else if (vue == 'encaissements')
                [
                  f.texte('recu'), f.texte('nom'), jourDe(f.date('le')), //
                  libelleMoyenFrais(f.texte('moyen')), f.texte('reference'),
                  montantSaisie(f.entier('montant'), f.texte('devise')),
                  f.texte('devise'), etatAffiche(f.texte('statut')).$1,
                ]
              else
                [
                  f.texte('jour'), f.entier('nombre'), //
                  montantSaisie(f.entier('total'), f.texte('devise')),
                  f.texte('devise'),
                ],
          ],
        ),
      ],
      boutonFlottant: !gere
          ? null
          : switch (vue) {
              'frais' => FloatingActionButton.extended(
                  onPressed: () => _creer(inscrits),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(t('Échéancier'))),
              'clotures' when user!.campus.isEmpty =>
                FloatingActionButton.extended(
                    onPressed: _cloturer,
                    icon: const Icon(Icons.lock_clock_rounded),
                    label: Text(t('Clôturer'))),
              _ => null,
            },
      body: VueAsync(
        valeur: liste,
        reessayer: () => ref.invalidate(dossiersEtabProvider(tous(vue))),
        contenu: (l) => ListeDonnees<Fiche>(
          key: ValueKey(vue),
          cle: 'frais-$vue',
          elements: l,
          entete: [
            ChoixPastilles<String>(
              options: [
                ('frais', t('Étudiants')),
                ('encaissements', t('Encaissements')),
                if (user?.campus.isEmpty ?? false) ('clotures', t('Clôtures')),
              ],
              valeur: vue,
              onChange: (v) => setState(() => _vue = v),
            ),
            const SizedBox(height: 12),
            ...avisLimite(l.length),
          ],
          texte: (f) =>
              '${f.texte('nom')} ${f.texte('matricule')} ${f.texte('recu')} ${f.texte('libelle')} ${f.texte('jour')}',
          filtres: [
            if (vue == 'frais') ...[
              Filtre(
                  'statut',
                  t('État'),
                  [
                    for (final s in ['du', 'partiel', 'solde'])
                      (s, etatAffiche(s).$1),
                  ],
                  (f, v) => f.texte('statut') == v),
              Filtre(
                  'promo',
                  t('Promotion'),
                  [
                    for (final p in {for (final f in l) f.texte('promoId')})
                      (p, p.replaceAll('_', ' ')),
                  ],
                  (f, v) => f.texte('promoId') == v),
            ],
          ],
          vide: EtatVide(
              icone: Icons.payments_rounded,
              titre: switch (vue) {
                'frais' => t('Aucun échéancier'),
                'encaissements' => t('Aucun encaissement'),
                _ => t('Aucune journée clôturée'),
              }),
          ligne: (context, f) => switch (vue) {
            'frais' => LigneDonnee(
                icone: Icons.person_rounded,
                titre: f.texte('nom'),
                detail:
                    '${f.texte('libelle')} · ${f.texte('promoId').replaceAll('_', ' ')}',
                valeur: montantTexte(f.entier('solde'), f.texte('devise')),
                etiquettes: [EtiquetteEtat(f.texte('statut'))],
                onTap: () => _detail(f, gere),
              ),
            'encaissements' => LigneDonnee(
                icone: Icons.receipt_rounded,
                titre: '${f.texte('recu')} · ${f.texte('nom')}',
                detail:
                    '${momentDe(f.date('le'))} · ${libelleMoyenFrais(f.texte('moyen'))}',
                valeur: montantTexte(f.entier('montant'), f.texte('devise')),
                etiquettes: [
                  if (f.texte('statut') == 'annule')
                    EtiquetteEtat(f.texte('statut')),
                ],
                action: Row(mainAxisSize: MainAxisSize.min, children: [
                  Builder(
                    builder: (b) => IconButton(
                        tooltip: t('Télécharger le PDF'),
                        onPressed: () => partagerPiece(
                            b, pieceRecuFrais(f, _nomEtab),
                            logo: lireLogo(ref)),
                        icon: const Icon(Icons.picture_as_pdf_rounded)),
                  ),
                  if (gere && f.texte('statut') == 'valide')
                    IconButton(
                        tooltip: t('Annuler l\'encaissement'),
                        onPressed: () => _annuler(f),
                        icon: Icon(Icons.undo_rounded,
                            color: context.encre(AppColors.danger))),
                ]),
              ),
            _ => LigneDonnee(
                icone: Icons.lock_clock_rounded,
                titre: dateCourte(DateTime.parse(f.texte('jour'))),
                detail: tn(f.entier('nombre'), '{n} encaissement',
                    '{n} encaissements'),
                valeur: montantTexte(f.entier('total'), f.texte('devise')),
              ),
          },
        ),
      ),
    );
  }
}

/// Situation d'un étudiant, sans aucun bouton de paiement.
class DetailFrais extends StatelessWidget {
  final Fiche f;
  final List<Widget> actions;
  const DetailFrais(this.f, {super.key, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final devise = f.texte('devise');
    return CarteInfos(
      titre: f.texte('libelle'),
      lignes: [
        (t('Étudiant'), f.texte('nom')),
        (t('Année'), f.texte('annee')),
        for (final e in f.fiches('echeances'))
          (
            t('Échéance du {date}', {'date': jourDe(e.date('date'))}),
            montantTexte(e.entier('montant'), devise)
          ),
        (t('Total'), montantTexte(f.entier('total'), devise)),
        for (final r in f.fiches('remises'))
          (
            r.texte('nature') == 'bourse' ? t('Bourse') : t('Remise'),
            '-${montantTexte(r.entier('montant'), devise)}'
          ),
        (t('Réglé'), montantTexte(f.entier('paye'), devise)),
        (t('Reste'), montantTexte(f.entier('solde'), devise)),
      ],
      actions: actions,
    );
  }
}
