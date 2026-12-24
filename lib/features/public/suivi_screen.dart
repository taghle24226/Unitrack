import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/libelles.dart';
import '../../core/utils/montants.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../plateforme/console_commun.dart';
import 'dossiers.dart';

final _suiviProvider = FutureProvider.autoDispose.family<Fiche, Dossier>(
    (ref, d) async => Fiche.reponse(await ref
        .watch(backendProvider)
        .appeler('public.suivi', {'demandeId': d.id, 'suivi': d.cle})));

/// Suivi d'une demande par l'établissement : confirmation, devis, bon de
/// commande et règlement.
class SuiviScreen extends ConsumerStatefulWidget {
  final Dossier dossier;
  const SuiviScreen({super.key, required this.dossier});

  @override
  ConsumerState<SuiviScreen> createState() => _SuiviScreenState();
}

class _SuiviScreenState extends ConsumerState<SuiviScreen> {
  Dossier get _d => widget.dossier;
  Map<String, Object?> get _acces => {'demandeId': _d.id, 'suivi': _d.cle};

  @override
  void initState() {
    super.initState();
    // Le lien d'un message ouvre le dossier ; l'appareil le retient ensuite.
    if (_d.id.isNotEmpty) {
      Future(() => ref.read(dossiersProvider.notifier).garder(_d));
    }
  }

  void _relire() => ref.invalidate(_suiviProvider(_d));

  Future<void> _formulaire(Future<Object?> Function() f) async {
    if (await f() != null && mounted) _relire();
  }

  Future<void> _confirmer() => _formulaire(() => ouvrirFormulaire(
        context,
        titre: t('Confirmer votre adresse'),
        champs: (_) => [
          ChampTexte('code', t('Code reçu par email'), max: 10, code: true),
        ],
        bouton: t('Confirmer'),
        action: 'public.confirmer',
        donnees: (v) => {'demandeId': _d.id, 'code': '${v['code']}'.trim()},
        succes: t('Adresse confirmée'),
      ));

  Future<void> _repondre(Fiche devis, bool accepte) => _formulaire(() =>
      ouvrirFormulaire(
        context,
        titre: accepte
            ? t('Accepter le devis {numero}', {'numero': devis.texte('numero')})
            : t('Refuser ce devis ?'),
        message: accepte
            ? t('Montant : {montant} pour {n} mois. Une facture sera émise.', {
                'montant':
                    montantTexte(devis.entier('total'), devis.texte('devise')),
                'n': devis.entier('dureeMois')
              })
            : null,
        champs: (_) => [
          if (accepte) ...[
            ChampTexte('signataire', t('Nom et fonction du signataire'),
                max: 100),
            ChampOui('conditions',
                t('J\'accepte le devis et ses conditions au nom de l\'établissement')),
          ],
        ],
        bouton: accepte ? t('Accepter') : t('Refuser'),
        danger: !accepte,
        action: 'public.devis',
        donnees: (v) => {
          ..._acces,
          'devisId': devis.id,
          'accepte': accepte,
          'conditionsAcceptees': v['conditions'] == true,
          'signataire': v['signataire'] ?? '',
        },
        succes: accepte ? t('Devis accepté') : t('Devis refusé'),
      ));

  Future<void> _bon(Fiche contrat) => _formulaire(() => ouvrirFormulaire(
        context,
        titre: t('Transmettre un bon de commande'),
        message: t(
            'Il est vérifié par UniTrack avant d\'être pris en compte. PDF, PNG ou JPEG, 3 Mo maximum.'),
        champs: (_) => [
          ChampTexte('numero', t('Numéro du bon'), max: 80),
          ChampDate('date', t('Date du bon'),
              initiale: jourIso(DateTime.now())),
          ChampFichier('fichier', t('Document signé')),
        ],
        bouton: t('Transmettre'),
        action: 'public.bon',
        donnees: (v) => {
          ..._acces,
          'contratId': contrat.id,
          'numero': v['numero'],
          'date': v['date'],
          'fichier': fichierTransmis(v['fichier']),
        },
        succes: t('Bon de commande transmis'),
      ));

  Future<void> _payer(Fiche f) => _formulaire(() =>
      declarerVirement(context, f, action: 'public.paiement', acces: _acces));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreApp(t('Suivi de ma demande'),
            accueil: AppRoutes.offres,
            actions: [
              IconButton(
                  tooltip: t('Actualiser'),
                  onPressed: _relire,
                  icon: const Icon(Icons.refresh_rounded)),
            ]),
        body: _d.id.isEmpty
            ? EtatVide(
                icone: Icons.link_off_rounded,
                titre: t('Lien incomplet'),
                message: t('Ouvrez le lien de suivi reçu par email.'))
            : VueAsync(
                valeur: ref.watch(_suiviProvider(_d)),
                reessayer: _relire,
                contenu: (r) => _contenu(context, r),
              ),
      );

  Widget _contenu(BuildContext context, Fiche r) {
    final demande = r.sous('demande');
    final societe = r.sous('societe');
    final contrats = r.fiches('contrats');
    final paiements = r.fiches('paiements');
    final statut = demande.texte('statut');
    final ouvert = contrats.any((c) => c.oui('ouvert'));
    return ListView(
      padding: margesPage(context, haut: 12),
      children: [
        Text(demande.texte('client.etablissement'),
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.textPrimaryColor)),
        const SizedBox(height: 14),
        if (statut == 'aConfirmer') ...[
          BandeauInfo(t(
              'Un code a été envoyé à {email}. Confirmez votre adresse pour que la demande soit étudiée.',
              {'email': demande.texte('client.email')})),
          const SizedBox(height: 12),
          GradientButton(label: t('Saisir le code'), onPressed: _confirmer),
        ] else if (ouvert)
          BandeauInfo(
              t('Votre espace est ouvert. Le lien d\'accès de l\'administrateur a été envoyé à {email}.',
                  {'email': demande.texte('client.email')}),
              icone: Icons.check_circle_outline_rounded,
              couleur: AppColors.success)
        else if (statut == 'confirmee')
          BandeauInfo(t(
              'Votre demande est à l\'étude. Vous recevrez un devis à cette même page.')),
        const SizedBox(height: 20),
        for (final v in r.fiches('devis')) ...[
          CarteInfos(
            titre: t('Devis {numero}', {'numero': v.texte('numero')}),
            lignes: [
              (t('État'), etatAffiche(v.texte('statut')).$1),
              (t('Offre'), v.texte('offre.nom')),
              (t('Étudiants inclus'), v.texte('quotas.etudiants')),
              (t('Campus inclus'), v.texte('quotas.campus')),
              for (final l in v.fiches('lignes'))
                (
                  l.texte('libelle'),
                  montantTexte(l.entier('montant'), v.texte('devise'))
                ),
              (t('Total'), montantTexte(v.entier('total'), v.texte('devise'))),
              (t('Durée'), t('{n} mois', {'n': v.entier('dureeMois')})),
              (t('Ouverture'), libelleDemarrage(v.texte('demarrage'))),
              (t('En cas de retard'), libelleRetard(v.texte('retard'))),
              (t('Conditions'), v.texte('conditions')),
              (t('Valable jusqu\'au'), jourTexte(v.date('valableJusquau'))),
            ],
            actions: [
              Builder(
                builder: (b) => OutlinedButton.icon(
                  onPressed: () => partagerPiece(b, pieceDevis(v, societe)),
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                  label: Text(t('PDF')),
                ),
              ),
              if (v.texte('statut') == 'envoye') ...[
                FilledButton(
                    onPressed: () => _repondre(v, true),
                    child: Text(t('Accepter'))),
                TextButton(
                    onPressed: () => _repondre(v, false),
                    child: Text(t('Refuser'))),
              ],
            ],
          ),
          const SizedBox(height: 14),
        ],
        for (final c in contrats)
          if (c.texte('demarrage').isNotEmpty) ...[
            CarteInfos(
              titre: t('Bon de commande'),
              lignes: c.champ('bonCommande') is Map
                  ? [
                      (t('Numéro'), c.texte('bonCommande.numero')),
                      (
                        t('État'),
                        etatAffiche(c.texte('bonCommande.statut')).$1
                      ),
                      (t('Motif'), c.texte('bonCommande.motif')),
                    ]
                  : [
                      (
                        t('État'),
                        c.texte('demarrage') == 'bonCommande'
                            ? t('Attendu pour ouvrir votre espace')
                            : t('Facultatif : son numéro sera ajouté à la facture')
                      ),
                    ],
              actions: [
                if (c.texte('bonCommande.statut') != 'valide')
                  OutlinedButton(
                      onPressed: () => _bon(c),
                      child: Text(t('Transmettre un bon de commande'))),
              ],
            ),
            const SizedBox(height: 14),
          ],
        for (final f in r.fiches('factures')) ...[
          CarteFactureClient(f,
              paiements: [
                for (final p in paiements)
                  if (p.texte('factureId') == f.id) p,
              ],
              payer: () => _payer(f)),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Déclaration d'un virement par l'établissement. Elle ne vaut pas règlement :
/// UniTrack compare d'abord avec son relevé bancaire.
Future<Map<String, dynamic>?> declarerVirement(BuildContext context, Fiche f,
        {required String action, required Map<String, Object?> acces}) =>
    ouvrirFormulaire(
      context,
      titre: t('Déclarer un virement'),
      message: t(
          'Indiquez le virement fait depuis votre banque. Il sera vérifié avant validation. N\'écrivez aucun numéro de carte.'),
      champs: (_) => [
        ChampMontant('montant', t('Montant viré'),
            devise: f.texte('devise'), initiale: f.entier('solde')),
        ChampTexte('reference', t('Référence du virement'), max: 80),
        ChampFichier('justificatif', t('Ordre de virement'),
            aide: t('PDF, PNG ou JPEG, 3 Mo maximum.')),
      ],
      bouton: t('Déclarer'),
      action: action,
      donnees: (v) => {
        ...acces,
        'factureId': f.id,
        'devise': f.texte('devise'),
        'montant': v['montant'],
        'reference': v['reference'],
        'justificatif': fichierTransmis(v['justificatif']),
      },
      succes: t('Virement déclaré, en cours de vérification'),
    );

/// Facture vue par l'établissement client.
class CarteFactureClient extends StatelessWidget {
  final Fiche f;
  final List<Fiche> paiements;
  final VoidCallback payer;
  const CarteFactureClient(this.f,
      {super.key, required this.paiements, required this.payer});

  @override
  Widget build(BuildContext context) {
    final devise = f.texte('devise');
    final ouverte = const ['emise', 'partielle'].contains(f.texte('statut'));
    return CarteInfos(
      titre: t('Facture {numero}', {'numero': f.texte('numero')}),
      lignes: [
        (t('État'), etatAffiche(f.texte('statut')).$1),
        (t('Total'), montantTexte(f.entier('total'), devise)),
        (t('Réglé'), montantTexte(f.entier('paye'), devise)),
        if (ouverte)
          (t('Reste à régler'), montantTexte(f.entier('solde'), devise)),
        (t('Échéance'), jourTexte(f.date('echeance'))),
        if (ouverte) ...[
          (t('Banque'), f.texte('emetteur.banque')),
          (t('Compte'), f.texte('emetteur.compte')),
        ],
        for (final p in paiements)
          (
            t('Virement {reference}', {'reference': p.texte('reference')}),
            [
              montantTexte(p.entier('montant'), devise),
              etatAffiche(p.texte('statut')).$1,
              p.texte('motifRejet'),
            ].where((x) => x.isNotEmpty).join(' · ')
          ),
      ],
      actions: [
        Builder(
          builder: (b) => OutlinedButton.icon(
            onPressed: () => partagerPiece(b, pieceFacture(f)),
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
            label: Text(t('PDF')),
          ),
        ),
        for (final p in paiements)
          if (p.texte('statut') == 'valide')
            Builder(
              builder: (b) => OutlinedButton(
                onPressed: () => partagerPiece(b, pieceRecu(p, f)),
                child: Text(t('Reçu {numero}', {'numero': p.texte('recu')})),
              ),
            ),
        if (ouverte)
          FilledButton(
              onPressed: payer, child: Text(t('Déclarer un virement'))),
      ],
    );
  }
}
