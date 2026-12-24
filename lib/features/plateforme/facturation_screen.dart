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
import 'clients_screen.dart';
import 'console_commun.dart';

/// Factures, virements, avoirs, remboursements et événements reçus.
class FacturationScreen extends ConsumerStatefulWidget {
  final String? vue;
  const FacturationScreen({super.key, this.vue});

  @override
  ConsumerState<FacturationScreen> createState() => _FacturationScreenState();
}

class _FacturationScreenState extends ConsumerState<FacturationScreen> {
  late String _vue = widget.vue ?? 'factures';

  List<String> _colonnes() => switch (_vue) {
        'factures' => [
            t('Numéro'), t('Client'), t('Date'), t('Échéance'), //
            t('État'), t('Total'), t('Réglé'), t('Solde'), t('Devise'),
          ],
        'paiements' => [
            t('Client'), t('Référence'), t('Déclaré le'), t('Validé le'), //
            t('État'), t('Montant'), t('Devise'), t('Reçu'),
          ],
        _ => [t('Facture'), t('Date'), t('Motif'), t('Montant'), t('Devise')],
      };

  List<Object?> _export(Fiche f) {
    final d = f.texte('devise');
    String m(String c) => montantSaisie(f.entier(c), d);
    return switch (_vue) {
      'factures' => [
          f.texte('numero'), f.texte('client.etablissement'), //
          jourTexte(f.date('emiseLe')), jourTexte(f.date('echeance')),
          etatAffiche(f.texte('statut')).$1, m('total'), m('paye'),
          f.entier('solde') < 0
              ? '-${montantSaisie(-f.entier('solde'), d)}'
              : m('solde'),
          d,
        ],
      'paiements' => [
          f.texte('client'), f.texte('reference'), //
          jourTexte(f.date('declareLe')), jourTexte(f.date('valideLe')),
          etatAffiche(f.texte('statut')).$1, m('montant'), d, f.texte('recu'),
        ],
      _ => [
          f.texte('factureNumero'), jourTexte(f.date('creeLe')), //
          f.texte('motif'), m('montant'), d,
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final vue = _vue;
    final liste = ref.watch(consoleListeProvider(vue));
    return PageConsole(
      titre: t('Facturation'),
      actions: [
        BoutonExport(
            nom: vue,
            colonnes: _colonnes(),
            lignes: () => [
                  for (final f in liste.valueOrNull ?? const <Fiche>[])
                    _export(f),
                ]),
      ],
      contenu: (context) => VueAsync(
        valeur: liste,
        reessayer: () => ref.invalidate(consoleListeProvider(vue)),
        contenu: (l) => ListeDonnees<Fiche>(
          key: ValueKey(vue),
          cle: 'console-$vue',
          colonne: colonneConsole,
          elements: l,
          entete: [
            ChoixPastilles<String>(
              options: [
                ('factures', t('Factures')),
                ('paiements', t('Virements')),
                ('avoirs', t('Avoirs')),
                ('remboursements', t('Remboursements')),
              ],
              valeur: vue,
              onChange: (v) => setState(() => _vue = v),
            ),
            const SizedBox(height: 12),
            if (l.length >= limiteConsole) ...[
              BandeauInfo(t(
                  'Seules les {n} pièces les plus récentes sont affichées.',
                  {'n': limiteConsole})),
              const SizedBox(height: 12),
            ],
          ],
          texte: (f) =>
              '${f.texte('numero')} ${f.texte('client.etablissement')} ${f.texte('client')} ${f.texte('reference')} ${f.texte('factureNumero')}',
          filtres: [
            if (vue == 'factures' || vue == 'paiements')
              Filtre(
                  'statut',
                  t('État'),
                  [
                    for (final s in vue == 'factures'
                        ? ['emise', 'partielle', 'payee', 'annulee']
                        : ['declare', 'valide', 'rejete', 'annule'])
                      (s, etatAffiche(s).$1),
                  ],
                  (f, v) => f.texte('statut') == v),
            Filtre(
                'devise',
                t('Devise'),
                [
                  for (final d in {for (final f in l) f.texte('devise')}) (d, d)
                ],
                (f, v) => f.texte('devise') == v),
          ],
          vide: EtatVide(
              icone: Icons.receipt_long_rounded,
              titre: switch (vue) {
                'factures' => t('Aucune facture'),
                'paiements' => t('Aucun virement déclaré'),
                'avoirs' => t('Aucun avoir'),
                _ => t('Aucun remboursement'),
              }),
          ligne: (context, f) => switch (vue) {
            'factures' => LigneFacture(f),
            'paiements' => LignePaiement(f,
                onTap: () => context.ouvrir(
                    '${AppRoutes.consoleFacturation}/${f.texte('factureId')}')),
            _ => LigneDonnee(
                icone: vue == 'avoirs'
                    ? Icons.note_alt_rounded
                    : Icons.undo_rounded,
                titre: [f.texte('numero'), f.texte('factureNumero')]
                    .where((x) => x.isNotEmpty)
                    .join(' · '),
                detail: '${jourTexte(f.date('creeLe'))} · ${f.texte('motif')}',
                valeur: montantTexte(f.entier('montant'), f.texte('devise')),
                onTap: () => context.ouvrir(
                    '${AppRoutes.consoleFacturation}/${f.texte('factureId')}'),
              ),
          },
        ),
      ),
    );
  }
}

class LignePaiement extends StatelessWidget {
  final Fiche p;
  final VoidCallback? onTap;
  final Widget? action;
  const LignePaiement(this.p, {super.key, this.onTap, this.action});

  @override
  Widget build(BuildContext context) => LigneDonnee(
        icone: Icons.account_balance_rounded,
        titre: '${p.texte('client')} · ${p.texte('reference')}',
        detail: [
          libelleMoyen(p.texte('moyen')),
          t('déclaré le {date}', {'date': jourTexte(p.date('declareLe'))}),
          p.texte('recu'),
          p.texte('motifRejet'),
        ].where((x) => x.isNotEmpty).join(' · '),
        valeur: montantTexte(p.entier('montant'), p.texte('devise')),
        etiquettes: [EtiquetteEtat(p.texte('statut'))],
        onTap: onTap,
        action: action,
      );
}

/// Une facture : lignes, règlements, avoirs, relances et reçu.
class FactureScreen extends ConsumerWidget {
  final String id;
  const FactureScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facture =
        ref.watch(consoleFicheProvider('plateforme/v1/factures/$id'));
    return PageConsole(
      titre: facture.valueOrNull?.texte('numero') ?? t('Facture'),
      actions: [
        if (facture.valueOrNull case final f?)
          Builder(
            builder: (b) => IconButton(
              tooltip: t('Télécharger le PDF'),
              icon: const Icon(Icons.picture_as_pdf_rounded),
              onPressed: () => partagerPiece(b, pieceFacture(f)),
            ),
          ),
      ],
      contenu: (context) => VueAsync(
        valeur: facture,
        contenu: (f) => f == null
            ? EtatVide(
                icone: Icons.receipt_long_rounded,
                titre: t('Facture introuvable'))
            : _Facture(f),
      ),
    );
  }
}

class _Facture extends ConsumerWidget {
  final Fiche f;
  const _Facture(this.f);

  String get devise => f.texte('devise');

  Future<void> _saisir(BuildContext context) => ouvrirFormulaire(
        context,
        titre: t('Saisir un virement reçu'),
        message:
            t('Il reste à valider ensuite, après lecture du relevé bancaire.'),
        champs: (_) => [
          ChampMontant('montant', t('Montant reçu'),
              devise: devise, initiale: f.entier('solde')),
          ChampTexte('reference', t('Référence du virement'), max: 80),
        ],
        bouton: t('Enregistrer'),
        action: 'paiement.saisir',
        donnees: (v) => {'factureId': f.id, 'devise': devise, ...v},
        succes: t('Virement à vérifier'),
      );

  Future<void> _valider(BuildContext context, Fiche p) => ouvrirFormulaire(
        context,
        titre: t('Valider ce virement'),
        message: t(
            'Recopiez le montant lu sur votre relevé bancaire. Une photo ou une capture d\'écran ne prouve pas un encaissement.'),
        champs: (_) => [
          ChampMontant('montant', t('Montant lu sur le relevé'),
              devise: p.texte('devise')),
        ],
        apercu: (context, v) {
          final m = v['montant'];
          if (m is! int) return const SizedBox.shrink();
          final reste = f.entier('solde') - m;
          return BandeauInfo(reste > 0
              ? t('Il restera {montant} à régler.',
                  {'montant': montantTexte(reste, devise)})
              : reste == 0
                  ? t(
                      'La facture sera entièrement réglée et la période du contrat s\'ouvrira.')
                  : t('Trop-perçu de {montant} : à rembourser ou à garder en compte.',
                      {'montant': montantTexte(-reste, devise)}));
        },
        bouton: t('Valider l\'encaissement'),
        action: 'paiement.valider',
        donnees: (v) => {'paiementId': p.id, 'montant': v['montant']},
        succes: t('Encaissement validé'),
      );

  Future<void> _rejeter(BuildContext context, Fiche p) => ouvrirFormulaire(
        context,
        titre: t('Rejeter ce virement ?'),
        message:
            t('Le client pourra déclarer à nouveau avec la bonne référence.'),
        champs: (_) => [ChampTexte('motif', t('Motif du rejet'), max: 500)],
        bouton: t('Rejeter'),
        danger: true,
        action: 'paiement.rejeter',
        donnees: (v) => {'paiementId': p.id, 'motif': v['motif']},
        succes: t('Virement rejeté'),
      );

  Future<void> _rembourser(BuildContext context, Fiche p) {
    final cle = cleUnique();
    final possible = [
      -f.entier('solde'),
      p.entier('montant') - p.entier('rembourse')
    ].reduce((a, b) => a < b ? a : b);
    return ouvrirFormulaire(
      context,
      titre: t('Enregistrer un remboursement'),
      message: t(
          'Effectuez d\'abord le virement depuis votre banque. UniTrack ne déplace aucune somme.'),
      champs: (_) => [
        ChampMontant('montant', t('Montant rendu'),
            devise: devise, initiale: possible),
        ChampTexte('reference', t('Référence du virement'), max: 80),
        ChampTexte('motif', t('Motif'), max: 500),
      ],
      bouton: t('Enregistrer'),
      danger: true,
      action: 'paiement.rembourser',
      donnees: (v) => {'paiementId': p.id, 'cle': cle, ...v},
      succes: t('Remboursement enregistré'),
    );
  }

  Future<void> _avoir(BuildContext context) {
    final cle = cleUnique();
    return ouvrirFormulaire(
      context,
      titre: t('Émettre un avoir'),
      message: t(
          'Il réduit la somme due sans modifier la facture. Il ne vaut pas règlement.'),
      champs: (_) => [
        ChampMontant('montant', t('Montant de l\'avoir'), devise: devise),
        ChampTexte('motif', t('Motif'), max: 500),
      ],
      bouton: t('Émettre l\'avoir'),
      action: 'facture.avoir',
      donnees: (v) => {'factureId': f.id, 'cle': cle, ...v},
      succes: t('Avoir émis'),
    );
  }

  Future<void> _relancer(BuildContext context) => ouvrirFormulaire(
        context,
        titre: t('Relancer le client ?'),
        message: t(
            'Le rappel est adressé au seul responsable administratif : {email}.',
            {'email': f.texte('client.email')}),
        champs: (_) => const [],
        bouton: t('Relancer'),
        action: 'facture.relancer',
        donnees: (_) => {'factureId': f.id},
        succes: t('Rappel préparé'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<Fiche> de(String c) => [
          for (final x in ref.watch(consoleListeProvider(c)).valueOrNull ??
              const <Fiche>[])
            if (x.texte('factureId') == f.id) x,
        ];
    final paiements = de('paiements');
    final avoirs = de('avoirs');
    final remboursements = de('remboursements');
    final ouverte = const ['emise', 'partielle'].contains(f.texte('statut'));
    final solde = f.entier('solde');
    String m(String c) => montantTexte(f.entier(c), devise);
    return ListView(
      padding: margesPage(context, sousBarre: true, colonne: colonneConsole),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(montantTexte(f.entier('total'), devise),
                style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor)),
            EtiquetteEtat(f.texte('statut')),
            if (f.oui('demonstration')) const EtiquetteDemo(),
          ],
        ),
        const SizedBox(height: 16),
        DeuxColonnes(
          gauche: [
            CarteInfos(
              titre: t('Facture'),
              lignes: [
                (t('Client'), f.texte('client.etablissement')),
                (t('Email'), f.texte('client.email')),
                (
                  t('Objet'),
                  f.texte('objet') == 'renouvellement'
                      ? t('Renouvellement')
                      : t('Première période')
                ),
                (t('Émise le'), jourTexte(f.date('emiseLe'))),
                (t('Échéance'), jourTexte(f.date('echeance'))),
                (t('Bon de commande'), f.texte('bonCommande')),
                for (final l in f.fiches('lignes'))
                  (
                    l.texte('libelle'),
                    montantTexte(l.entier('montant'), devise)
                  ),
                (t('Total'), m('total')),
                if (f.entier('credite') > 0) (t('Avoirs'), m('credite')),
                (t('Réglé'), m('paye')),
                if (f.entier('rembourse') > 0) (t('Remboursé'), m('rembourse')),
                (
                  solde < 0 ? t('Trop-perçu') : t('Reste à régler'),
                  montantTexte(solde.abs(), devise)
                ),
                if (f.entier('relances') > 0)
                  (
                    t('Relances'),
                    '${f.entier('relances')} · ${jourTexte(f.date('relanceLe'))}'
                  ),
              ],
              actions: [
                if (ouverte)
                  FilledButton(
                      onPressed: () => _saisir(context),
                      child: Text(t('Saisir un virement'))),
                if (ouverte)
                  OutlinedButton(
                      onPressed: () => _relancer(context),
                      child: Text(t('Relancer'))),
                if (f.entier('credite') < f.entier('total'))
                  OutlinedButton(
                      onPressed: () => _avoir(context),
                      child: Text(t('Émettre un avoir'))),
              ],
            ),
          ],
          droite: [
            CarteListe(
              titre: t('Virements'),
              vide: t('Aucun virement déclaré.'),
              lignes: [
                for (final p in paiements)
                  LignePaiement(p,
                      action: _ActionsPaiement(p,
                          facture: f,
                          valider: () => _valider(context, p),
                          rejeter: () => _rejeter(context, p),
                          rembourser: solde < 0 &&
                                  p.entier('montant') > p.entier('rembourse')
                              ? () => _rembourser(context, p)
                              : null)),
              ],
            ),
            if (avoirs.isNotEmpty)
              CarteListe(titre: t('Avoirs'), vide: '', lignes: [
                for (final a in avoirs)
                  LigneDonnee(
                    icone: Icons.note_alt_rounded,
                    titre: a.texte('numero'),
                    detail:
                        '${jourTexte(a.date('creeLe'))} · ${a.texte('motif')}',
                    valeur: montantTexte(a.entier('montant'), devise),
                    action: Builder(
                      builder: (b) => IconButton(
                        tooltip: t('Télécharger le PDF'),
                        icon: const Icon(Icons.picture_as_pdf_rounded),
                        onPressed: () => partagerPiece(b, pieceAvoir(a, f)),
                      ),
                    ),
                  ),
              ]),
            if (remboursements.isNotEmpty)
              CarteListe(titre: t('Remboursements'), vide: '', lignes: [
                for (final r in remboursements)
                  LigneDonnee(
                    icone: Icons.undo_rounded,
                    titre: r.texte('reference'),
                    detail:
                        '${jourTexte(r.date('creeLe'))} · ${r.texte('motif')}',
                    valeur: montantTexte(r.entier('montant'), devise),
                  ),
              ]),
            if (f.texte('demandeId').isNotEmpty)
              LigneDonnee(
                icone: Icons.folder_open_rounded,
                titre: t('Dossier commercial'),
                detail: t('Demande, devis et contrat'),
                onTap: () => context.ouvrir(
                    '${AppRoutes.consoleOffres}/demandes/${f.texte('demandeId')}'),
              ),
          ],
        ),
      ],
    );
  }
}

class _ActionsPaiement extends ConsumerWidget {
  final Fiche p, facture;
  final VoidCallback valider, rejeter;
  final VoidCallback? rembourser;
  const _ActionsPaiement(this.p,
      {required this.facture,
      required this.valider,
      required this.rejeter,
      required this.rembourser});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PopupMenuButton<VoidCallback>(
        tooltip: t('Plus d\'actions'),
        onSelected: (f) => f(),
        itemBuilder: (_) => [
          if (p.texte('justificatif').isNotEmpty)
            PopupMenuItem(
              value: () => ouvrirLien(context, () async {
                final b = ref.read(backendProvider);
                final r = await appelerServeur(
                    context, ref, 'justificatif.ouvrir', {'paiementId': p.id});
                return b.lien('${r['billet']}');
              }),
              child: Text(t('Ouvrir le justificatif')),
            ),
          if (p.texte('statut') == 'declare') ...[
            PopupMenuItem(
                value: valider, child: Text(t('Valider l\'encaissement'))),
            PopupMenuItem(value: rejeter, child: Text(t('Rejeter'))),
          ],
          if (p.texte('statut') == 'valide') ...[
            PopupMenuItem(
                value: () => partagerPiece(context, pieceRecu(p, facture)),
                child: Text(t('Télécharger le reçu'))),
            if (rembourser != null)
              PopupMenuItem(
                  value: rembourser,
                  child: Text(t('Enregistrer un remboursement'))),
          ],
          if (p.texte('statut') == 'rejete' || p.texte('statut') == 'annule')
            PopupMenuItem(enabled: false, child: Text(t('Aucune action'))),
        ],
      );
}
