import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/libelles.dart';
import '../../core/utils/montants.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/logo.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../auth/providers/session_provider.dart';
import 'console_commun.dart';

bool _peut(WidgetRef ref, String permission) {
  final p = ref.watch(currentUserProvider).valueOrNull?.plateforme ?? {};
  return p.contains('proprietaire') || p.contains(permission);
}

/// Établissements clients.
class ClientsScreen extends ConsumerWidget {
  const ClientsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etabs = ref.watch(consoleEtablissementsProvider);
    // L'équipe d'assistance voit les établissements, pas leurs contrats.
    final voitContrats =
        _peut(ref, 'etablissements') || _peut(ref, 'facturation');
    final contrats = {
      if (voitContrats)
        for (final c
            in ref.watch(consoleListeProvider('contrats')).valueOrNull ??
                const <Fiche>[])
          c.id: c,
    };
    String contratDe(Fiche e) =>
        contrats[e.texte('contratId')]?.texte('statut') ?? '';
    return PageConsole(
      titre: t('Établissements'),
      actions: [
        BoutonExport(
          nom: 'etablissements',
          colonnes: [
            t('Établissement'), t('Ville'), t('Pays'), t('État'), //
            t('Contrat'), t('Offre'), t('Échéance'), t('Responsable'),
            t('Email'),
          ],
          lignes: () => [
            for (final e in etabs.valueOrNull ?? const <Fiche>[])
              [
                e.texte('nom'),
                e.texte('ville'),
                e.texte('pays'),
                etatAffiche(e.texte('etat')).$1,
                etatAffiche(contratDe(e)).$1,
                contrats[e.texte('contratId')]?.texte('offre.nom'),
                jourTexte(contrats[e.texte('contratId')]?.date('fin')),
                e.texte('responsable.nom'),
                e.texte('responsable.email'),
              ],
          ],
        ),
      ],
      contenu: (context) => VueAsync(
        valeur: etabs,
        reessayer: () => ref.invalidate(consoleEtablissementsProvider),
        contenu: (liste) => ListeDonnees<Fiche>(
          cle: 'console-etablissements',
          colonne: colonneConsole,
          elements: liste,
          texte: (e) =>
              '${e.texte('nom')} ${e.texte('sigle')} ${e.texte('ville')} ${e.texte('responsable.email')}',
          filtres: [
            Filtre(
                'etat',
                t('État'),
                [
                  for (final s in ['actif', 'suspendu', 'archive'])
                    (s, etatAffiche(s).$1),
                ],
                (e, v) => e.texte('etat') == v),
            if (voitContrats)
              Filtre(
                  'contrat',
                  t('Contrat'),
                  [
                    for (final s in [
                      'essai', 'actif', 'grace', 'expire', 'resilie' //
                    ])
                      (s, etatAffiche(s).$1),
                  ],
                  (e, v) => contratDe(e) == v),
          ],
          vide: EtatVide(
              icone: Icons.apartment_rounded,
              titre: t('Aucun établissement'),
              message: t(
                  'Un espace est créé au premier règlement, au bon de commande validé ou à l\'ouverture d\'un essai.')),
          ligne: (context, e) {
            final c = contrats[e.texte('contratId')];
            return LigneDonnee(
              icone: Icons.apartment_rounded,
              titre: e.texte('nom'),
              detail: [
                [e.texte('ville'), e.texte('pays')]
                    .where((x) => x.isNotEmpty)
                    .join(', '),
                if (c != null) c.texte('offre.nom'),
                if (c?.date('fin') != null)
                  t('jusqu\'au {date}', {'date': jourTexte(c!.date('fin'))}),
              ].where((x) => x.isNotEmpty).join(' · '),
              etiquettes: [
                if (e.texte('etat') != 'actif')
                  EtiquetteEtat(e.texte('etat'))
                else if (c != null)
                  EtiquetteEtat(c.texte('statut')),
                if (e.oui('demonstration')) const EtiquetteDemo(),
              ],
              onTap: () =>
                  context.ouvrir('${AppRoutes.consoleEtablissements}/${e.id}'),
            );
          },
        ),
      ),
    );
  }
}

class EtiquetteDemo extends StatelessWidget {
  const EtiquetteDemo({super.key});

  @override
  Widget build(BuildContext context) =>
      Etiquette(t('Démonstration'), couleur: AppColors.indigo);
}

final _consommationProvider = FutureProvider.autoDispose.family<Fiche, String>(
    (ref, id) async => Fiche.reponse(await ref
        .watch(backendProvider)
        .appeler('plateforme.consommation', {'institutionId': id})));

/// Fiche d'un client : état, contrat, consommation, factures, historique.
class ClientScreen extends ConsumerWidget {
  final String id;
  const ClientScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageConsole(
        titre: t('Établissement'),
        contenu: (context) => VueAsync(
          valeur: ref.watch(consoleFicheProvider('institutions/$id')),
          contenu: (e) => e == null
              ? EtatVide(
                  icone: Icons.apartment_rounded,
                  titre: t('Établissement introuvable'))
              : _Fiche(e),
        ),
      );
}

class _Fiche extends ConsumerWidget {
  final Fiche e;
  const _Fiche(this.e);

  Future<void> _etat(BuildContext context, String vers) {
    final (titre, message, bouton) = switch (vers) {
      'actif' => (
          t('Réactiver cet établissement ?'),
          t('Ses membres retrouvent l\'accès prévu par le contrat.'),
          t('Réactiver')
        ),
      'suspendu' => (
          t('Suspendre cet établissement ?'),
          t('Tous ses membres perdent l\'accès immédiatement. Les données sont conservées. Pour un simple retard de paiement, préférez les conditions prévues au contrat.'),
          t('Suspendre')
        ),
      _ => (
          t('Archiver cet établissement ?'),
          t('L\'espace se ferme et sort des listes courantes. Aucune donnée n\'est supprimée ; il peut être réactivé.'),
          t('Archiver')
        ),
    };
    return ouvrirFormulaire(
      context,
      titre: titre,
      message: message,
      champs: (_) =>
          [ChampTexte('motif', t('Motif, gardé au journal'), max: 500)],
      bouton: bouton,
      danger: vers != 'actif',
      action: 'plateforme.etat',
      donnees: (v) =>
          {'institutionId': e.id, 'etat': vers, 'motif': v['motif']},
      succes: t('État modifié'),
    );
  }

  Future<void> _modifier(BuildContext context) => ouvrirFormulaire(
        context,
        titre: t('Fiche du client'),
        champs: (_) => [
          ChampTexte('nom', t('Nom de l\'établissement'),
              initiale: e.texte('nom'), max: 150),
          ChampTexte('sigle', t('Sigle'),
              initiale: e.texte('sigle'), max: 20, requis: false),
          ChampTexte('pays', t('Pays'), initiale: e.texte('pays'), max: 60),
          ChampTexte('ville', t('Ville'),
              initiale: e.texte('ville'), max: 80, requis: false),
          ChampTexte('contact', t('Responsable'),
              initiale: e.texte('responsable.nom'), max: 100),
          ChampTexte('email', t('Email du responsable'),
              initiale: e.texte('responsable.email'), email: true),
        ],
        bouton: t('Enregistrer'),
        action: 'plateforme.fiche',
        donnees: (v) => {'institutionId': e.id, ...v},
        succes: t('Fiche enregistrée'),
      );

  Future<void> _inviter(BuildContext context) => ouvrirFormulaire(
        context,
        titre: t('Renvoyer l\'invitation'),
        message: t(
            'L\'ancien lien ne fonctionnera plus. Le nouveau est valable 14 jours, pour cette seule adresse.'),
        champs: (_) => [
          ChampTexte('contact', t('Responsable'),
              initiale: e.texte('responsable.nom'), max: 100),
          ChampTexte('email', t('Email'),
              initiale: e.texte('responsable.email'), email: true),
        ],
        bouton: t('Préparer l\'invitation'),
        action: 'plateforme.invitation',
        donnees: (v) => {'institutionId': e.id, ...v},
        succes: t('Invitation préparée'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gere = _peut(ref, 'etablissements');
    final facture = _peut(ref, 'facturation');
    final etat = e.texte('etat');
    List<Fiche> de(String c, [String champ = 'institutionId']) => [
          for (final f in ref.watch(consoleListeProvider(c)).valueOrNull ??
              const <Fiche>[])
            if (f.texte(champ) == e.id) f,
        ];
    final contrat = gere || facture
        ? ref
            .watch(consoleFicheProvider(
                'plateforme/v1/contrats/${e.texte('contratId')}'))
            .valueOrNull
        : null;
    final contratId = e.texte('contratId');
    // La facture initiale précède l'espace : elle est reliée par le contrat.
    final factures = facture
        ? [
            for (final f
                in ref.watch(consoleListeProvider('factures')).valueOrNull ??
                    const <Fiche>[])
              if (f.texte('contratId') == contratId) f,
          ]
        : const <Fiche>[];
    final tickets = _peut(ref, 'assistance')
        ? (ref.watch(consoleTicketsProvider).valueOrNull ?? const [])
            .where((x) => x.id.startsWith('${e.id}/'))
            .toList()
        : const <Fiche>[];
    final journal = _peut(ref, 'audit') ? de('journal') : const <Fiche>[];
    return ListView(
      padding: margesPage(context, sousBarre: true, colonne: colonneConsole),
      children: [
        Row(children: [
          LogoEtablissement(e.id, taille: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Text(e.texte('nom'),
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor)),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          EtiquetteEtat(etat),
          Etiquette(
              switch (e.texte('acces')) {
                'complet' => t('Accès complet'),
                'lectureSeule' => t('Lecture seule'),
                _ => t('Accès fermé'),
              },
              couleur: e.texte('acces') == 'complet'
                  ? AppColors.success
                  : AppColors.warning),
          if (e.oui('demonstration')) const EtiquetteDemo(),
        ]),
        const SizedBox(height: 16),
        DeuxColonnes(
          gauche: [
            CarteInfos(
              titre: t('Fiche'),
              lignes: [
                (t('Sigle'), e.texte('sigle')),
                (t('Ville'), e.texte('ville')),
                (t('Pays'), e.texte('pays')),
                (t('Responsable'), e.texte('responsable.nom')),
                (t('Email'), e.texte('responsable.email')),
                (t('Code d\'accès des membres'), e.texte('code')),
                (t('Créé le'), jourTexte(e.date('creeLe'))),
                if (etat != 'actif') (t('Motif'), e.texte('etatMotif')),
              ],
              actions: [
                if (gere) ...[
                  OutlinedButton(
                      onPressed: () => _modifier(context),
                      child: Text(t('Modifier'))),
                  OutlinedButton(
                      onPressed: () => _inviter(context),
                      child: Text(t('Renvoyer l\'invitation'))),
                  if (etat == 'actif')
                    OutlinedButton(
                        onPressed: () => _etat(context, 'suspendu'),
                        child: Text(t('Suspendre')))
                  else
                    OutlinedButton(
                        onPressed: () => _etat(context, 'actif'),
                        child: Text(t('Réactiver'))),
                  if (etat != 'archive')
                    OutlinedButton(
                        onPressed: () => _etat(context, 'archive'),
                        child: Text(t('Archiver'))),
                ],
              ],
            ),
            if (gere) _Consommation(e.id),
          ],
          droite: [
            if (contrat != null) CarteContrat(contrat, gere: facture),
            if (facture)
              CarteListe(
                titre: t('Factures'),
                vide: t('Aucune facture.'),
                lignes: [for (final f in factures) LigneFacture(f)],
              ),
            if (_peut(ref, 'assistance'))
              CarteListe(
                titre: t('Assistance'),
                vide: t('Aucune demande.'),
                lignes: [
                  for (final x in tickets.take(5))
                    LigneDonnee(
                      icone: Icons.support_agent_rounded,
                      titre: x.texte('sujet'),
                      detail: momentTexte(x.date('majLe')),
                      etiquettes: [EtiquetteEtat(x.texte('statut'))],
                      onTap: () => context
                          .ouvrir('${AppRoutes.consoleAssistance}/${x.id}'),
                    ),
                ],
              ),
          ],
        ),
        if (_peut(ref, 'audit')) ...[
          const SizedBox(height: 10),
          CarteListe(
            titre: t('Historique'),
            vide: t('Aucune opération enregistrée.'),
            lignes: [for (final j in journal.take(15)) LigneJournal(j)],
          ),
        ],
      ],
    );
  }
}

class _Consommation extends ConsumerWidget {
  final String id;
  const _Consommation(this.id);

  @override
  Widget build(BuildContext context, WidgetRef ref) => Carte(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreSection(t('Consommation')),
            const SizedBox(height: 4),
            Text(t('Compteurs seulement : ni notes, ni messages, ni travaux ne sont consultables d\'ici.'),
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor)),
            const SizedBox(height: 12),
            VueAsync(
              valeur: ref.watch(_consommationProvider(id)),
              reessayer: () => ref.invalidate(_consommationProvider(id)),
              contenu: (c) => Column(children: [
                JaugeQuota(t('Étudiants actifs'), c.entier('etudiants'),
                    c.entierOuNul('quotas.etudiants')),
                JaugeQuota(t('Campus'), c.entier('campus'),
                    c.entierOuNul('quotas.campus')),
                JaugeQuota(t('Membres'), c.entier('membres'), null),
                JaugeQuota(t('Classes'), c.entier('classes'), null),
              ]),
            ),
          ],
        ),
      );
}

/// Usage comparé au quota du contrat, toujours écrit en chiffres.
class JaugeQuota extends StatelessWidget {
  final String label;
  final int valeur;
  final int? quota;
  const JaugeQuota(this.label, this.valeur, this.quota, {super.key});

  @override
  Widget build(BuildContext context) {
    final part = quota == null || quota == 0 ? null : valeur / quota!;
    final couleur = part != null && part >= 1
        ? AppColors.danger
        : part != null && part >= 0.9
            ? AppColors.warning
            : context.accent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor))),
          Text(
              quota == null
                  ? '$valeur'
                  : t('{n} sur {total}', {'n': valeur, 'total': quota!}),
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor)),
        ]),
        if (part != null) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: part.clamp(0, 1).toDouble(),
                minHeight: 6,
                color: couleur,
                semanticsLabel: label,
                backgroundColor: context.borderColor),
          ),
        ],
      ]),
    );
  }
}

/// Contrat et ses opérations.
class CarteContrat extends StatelessWidget {
  final Fiche c;
  final bool gere;
  const CarteContrat(this.c, {super.key, required this.gere});

  @override
  Widget build(BuildContext context) {
    final statut = c.texte('statut');
    final devise = c.texte('devise');
    return CarteInfos(
      titre: t('Contrat'),
      lignes: [
        (t('Client'), c.texte('client.etablissement')),
        (t('État'), etatAffiche(statut).$1),
        (t('Offre'), c.texte('offre.nom')),
        (
          t('Montant'),
          c.entier('montant') == 0
              ? t('Sans montant')
              : t('{montant} pour {n} mois', {
                  'montant': montantTexte(c.entier('montant'), devise),
                  'n': c.entier('dureeMois')
                })
        ),
        (t('Début'), jourTexte(c.date('debut'))),
        (t('Échéance'), jourTexte(c.date('fin'))),
        (t('Fin du délai de grâce'), jourTexte(c.date('finGrace'))),
        (t('Étudiants inclus'), c.texte('quotas.etudiants')),
        (t('Campus inclus'), c.texte('quotas.campus')),
        (t('Modules'), c.textes('modules').map(libelleModule).join(', ')),
        (t('Ouverture'), libelleDemarrage(c.texte('demarrage'))),
        (t('En cas de retard'), libelleRetard(c.texte('retard'))),
        (t('Accepté par'), c.texte('signataire')),
        (t('Conditions'), c.texte('conditions')),
      ],
      actions: [
        if (gere && c.texte('institutionId').isNotEmpty && statut != 'resilie')
          OutlinedButton(
            onPressed: () => ouvrirFormulaire(
              context,
              titre: t('Préparer le renouvellement ?'),
              message: t(
                  'Une facture est émise aux conditions du contrat. La nouvelle période commence à son règlement, sans perdre de jours déjà payés.'),
              champs: (_) => const [],
              bouton: t('Émettre la facture'),
              action: 'contrat.renouveler',
              donnees: (_) => {'contratId': c.id},
              succes: t('Facture de renouvellement prête'),
            ),
            child: Text(t('Renouveler')),
          ),
        if (gere &&
            const ['actif', 'grace', 'expire', 'essai'].contains(statut))
          OutlinedButton(
            onPressed: () => ouvrirFormulaire(
              context,
              titre: t('Résilier ce contrat ?'),
              message: t(
                  'L\'espace passe en lecture seule : consultation et export restent possibles. Les factures ne changent pas.'),
              champs: (_) =>
                  [ChampTexte('motif', t('Motif, gardé au journal'), max: 500)],
              bouton: t('Résilier'),
              danger: true,
              action: 'contrat.resilier',
              donnees: (v) => {'contratId': c.id, 'motif': v['motif']},
              succes: t('Contrat résilié'),
            ),
            child: Text(t('Résilier')),
          ),
      ],
    );
  }
}

class LigneFacture extends StatelessWidget {
  final Fiche f;
  const LigneFacture(this.f, {super.key});

  @override
  Widget build(BuildContext context) {
    final retard = const ['emise', 'partielle'].contains(f.texte('statut')) &&
        (f.date('echeance')?.isBefore(DateTime.now()) ?? false);
    return LigneDonnee(
      icone: Icons.receipt_long_rounded,
      titre: '${f.texte('numero')} · ${f.texte('client.etablissement')}',
      detail: t('Émise le {date}, échéance le {echeance}', {
        'date': jourTexte(f.date('emiseLe')),
        'echeance': jourTexte(f.date('echeance'))
      }),
      valeur: montantTexte(f.entier('total'), f.texte('devise')),
      etiquettes: [
        EtiquetteEtat(f.texte('statut')),
        if (retard) Etiquette(t('En retard'), couleur: AppColors.danger),
      ],
      onTap: () => context.ouvrir('${AppRoutes.consoleFacturation}/${f.id}'),
    );
  }
}

/// Opération du journal, en clair.
class LigneJournal extends StatelessWidget {
  final Fiche j;
  const LigneJournal(this.j, {super.key});

  @override
  Widget build(BuildContext context) => LigneDonnee(
        titre: libelleOperation(j.texte('action')),
        detail: [
          momentTexte(j.date('le')),
          j.texte('email'),
          j.texte('detail.numero'),
          j.texte('detail.motif'),
        ].where((x) => x.isNotEmpty).join(' · '),
      );
}

String libelleOperation(String action) => switch (action) {
      'recrutement.affectation' => t('Recruteurs d\'un échange modifiés'),
      'offre.publication' => t('Offre de vacation publiée'),
      'offre.cloture' => t('Offre de vacation clôturée'),
      'vacataire.validation' => t('Enseignant vacataire invité'),
      'vacataire.refus' => t('Accès vacataire non accordé'),
      'reseau.reglage' => t('Réseau de vacations réglé'),
      'technique.relance' => t('Événement technique relancé'),
      'offre.version' => t('Nouvelle version d\'une offre'),
      'offre.visibilite' => t('Visibilité d\'une offre'),
      'devis.envoi' => t('Devis envoyé'),
      'facture.emission' => t('Facture émise'),
      'facture.relance' => t('Facture relancée'),
      'bon.validation' => t('Bon de commande validé'),
      'bon.rejet' => t('Bon de commande rejeté'),
      'paiement.validation' => t('Paiement validé'),
      'paiement.rejet' => t('Paiement rejeté'),
      'avoir.emission' => t('Avoir émis'),
      'remboursement' => t('Remboursement enregistré'),
      'contrat.activation' => t('Contrat activé'),
      'contrat.grace' => t('Contrat en délai de grâce'),
      'contrat.expire' => t('Contrat expiré'),
      'contrat.resiliation' => t('Contrat résilié'),
      'etablissement.creation' => t('Espace créé'),
      'etablissement.actif' => t('Établissement réactivé'),
      'etablissement.suspendu' => t('Établissement suspendu'),
      'etablissement.archive' => t('Établissement archivé'),
      'etablissement.fiche' => t('Fiche modifiée'),
      'invitation.responsable' => t('Invitation du responsable renvoyée'),
      'ticket.reponse' => t('Réponse de l\'assistance'),
      'annonce.publication' => t('Annonce publiée'),
      'acces.demande' => t('Accès d\'assistance demandé'),
      'acces.consultation' => t('Diagnostic consulté'),
      'equipe.droits' => t('Droits de l\'équipe modifiés'),
      'societe.identite' => t('Identité de la société modifiée'),
      'courriel.transmis' => t('Message transmis'),
      'responsable.arrivee' => t('Arrivée du responsable'),
      'acces.accord' || 'support.accord' => t('Accès d\'assistance accordé'),
      'acces.refus' || 'support.refus' => t('Accès d\'assistance refusé'),
      'proprietaire.initialisation' => t('Compte propriétaire enregistré'),
      'contrat.actif' => t('Contrat rétabli'),
      'carnet.report' => t('Notes reportées au carnet'),
      'classe.creation' => t('Classe créée'),
      'classe.qcm' => t('QCM publié'),
      'classe.ajouter' => t('Étudiants ajoutés à une classe'),
      'classe.accepter' => t('Demande de classe acceptée'),
      'classe.refuser' => t('Demande de classe refusée'),
      'classe.exclure' => t('Étudiant retiré d\'une classe'),
      'classe.groupe' => t('Groupe modifié'),
      'classe.coenseignant' => t('Enseignant ajouté à une classe'),
      'classe.retraitEnseignant' => t('Enseignant retiré d\'une classe'),
      'classe.archivage' => t('Classe archivée'),
      'classe.reprise' => t('Classe rouverte'),
      'document.emission' => t('Document émis'),
      'document.annulation' => t('Document annulé'),
      'etudiants.import' => t('Étudiants importés'),
      'etudiant.sortie' => t('Sortie d\'un étudiant'),
      'etudiant.reinscription' => t('Réinscription'),
      'etudiant.redoublement' => t('Redoublement'),
      'etudiant.transfert' => t('Transfert'),
      'candidature.admise' => t('Candidature admise'),
      'candidature.refusee' => t('Candidature refusée'),
      'candidature.complement' => t('Complément demandé'),
      'reclamation.reponse' => t('Réclamation traitée'),
      'export' => t('Données exportées'),
      'filiere' => t('Formation modifiée'),
      'structure.campus' => t('Campus modifié'),
      'structure.faculte' => t('Faculté modifiée'),
      'structure.departement' => t('Département modifié'),
      'structure.salle' => t('Salle modifiée'),
      'frais.creation' => t('Échéancier créé'),
      'frais.encaissement' => t('Frais encaissés'),
      'frais.annulation' => t('Encaissement annulé'),
      'frais.cloture' => t('Journée de caisse close'),
      'frais.bourse' => t('Bourse accordée'),
      'frais.remise' => t('Remise accordée'),
      'module.frais' => t('Frais de scolarité activés ou coupés'),
      'membre.invitation' => t('Personne invitée'),
      'membre.roles' => t('Rôles modifiés'),
      'membre.actif' => t('Accès validé'),
      'membre.suspendu' => t('Accès suspendu'),
      'membre.refuse' => t('Demande refusée'),
      'parametres' => t('Réglages modifiés'),
      'examen.creation' => t('Examen ajouté'),
      'examen.modification' => t('Examen modifié'),
      'examen.annulation' => t('Examen annulé'),
      'heures.validation' => t('Heures validées'),
      'heures.correction' => t('Heures corrigées'),
      'charge.contrat' => t('Obligation de service modifiée'),
      _ => action,
    };
