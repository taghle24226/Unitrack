import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/montants.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/verre.dart';
import '../../models/fiche.dart';
import '../../services/auth_service.dart';
import '../auth/providers/session_provider.dart';
import 'console_commun.dart';
import 'etat_technique.dart';

/// Période des montants et devise affichée, gardées pendant la session.
final _periodeProvider = StateProvider((_) => 30);
final _deviseProvider = StateProvider((_) => '');

final _indicateursProvider = FutureProvider.autoDispose<Fiche>((ref) async {
  // Un paiement validé ou une facture émise recalcule la page.
  ref.watch(consoleListeProvider('factures'));
  return Fiche.reponse(await ref.watch(backendProvider).appeler(
      'plateforme.indicateurs', {'jours': ref.watch(_periodeProvider)}));
});

/// Ce que mesure un indicateur, d'où il vient, et où mène chaque pièce.
class _Indicateur {
  final String cle, titre, definition, source;
  final IconData icone;
  final bool versFacture;
  const _Indicateur(
      this.cle, this.icone, this.titre, this.definition, this.source,
      {this.versFacture = false});
}

List<_Indicateur> _nombres() => [
      _Indicateur(
          'nombres.actifs',
          Icons.apartment_rounded,
          t('Clients actifs'),
          t('Établissements ouverts dont le contrat est actif ou en délai de grâce. Les essais n\'y sont pas comptés.'),
          t('Établissements et contrats')),
      _Indicateur(
          'nombres.essais',
          Icons.science_rounded,
          t('Essais en cours'),
          t('Établissements ouverts gratuitement pour une durée limitée.'),
          t('Contrats')),
      _Indicateur(
          'nombres.echeances',
          Icons.event_rounded,
          t('Échéances à 30 jours'),
          t('Contrats et essais qui se terminent dans les 30 prochains jours.'),
          t('Contrats')),
      _Indicateur(
          'nombres.impayees',
          Icons.pending_actions_rounded,
          t('Factures à régler'),
          t('Factures émises dont il reste une somme à recevoir.'),
          t('Factures'),
          versFacture: true),
    ];

List<_Indicateur> _montants() => [
      _Indicateur(
          'montants.encaisse',
          Icons.account_balance_wallet_rounded,
          t('Encaissé'),
          t('Virements vérifiés et validés pendant la période. Ni les factures en attente ni les essais n\'y figurent.'),
          t('Paiements validés'),
          versFacture: true),
      _Indicateur(
          'montants.facture',
          Icons.receipt_long_rounded,
          t('Facturé'),
          t('Total des factures émises pendant la période, réglées ou non.'),
          t('Factures'),
          versFacture: true),
      _Indicateur(
          'montants.du',
          Icons.hourglass_bottom_rounded,
          t('Reste à recevoir'),
          t('Somme des soldes des factures non réglées, toutes périodes.'),
          t('Factures'),
          versFacture: true),
      _Indicateur(
          'montants.rembourse',
          Icons.undo_rounded,
          t('Remboursé'),
          t('Remboursements enregistrés pendant la période.'),
          t('Remboursements'),
          versFacture: true),
      _Indicateur(
          'montants.recurrent',
          Icons.autorenew_rounded,
          t('Revenu mensuel des contrats'),
          t('Montant de chaque contrat réglé et en cours, divisé par sa durée en mois.'),
          t('Contrats actifs')),
    ];

class VueGeneraleScreen extends ConsumerWidget {
  const VueGeneraleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageConsole(
        racine: true,
        titre: t('Vue générale'),
        // Sur un écran plus large, la navigation porte ces actions.
        actions: LargeurNavigation.de(context) > 0
            ? null
            : [
                IconButton(
                  tooltip: t('Mes établissements'),
                  icon: const Icon(Icons.swap_horiz_rounded),
                  onPressed: () => context.go(AppRoutes.etablissements),
                ),
                IconButton(
                  tooltip: t('Paramètres'),
                  icon: const Icon(Icons.settings_rounded),
                  onPressed: () => context.ouvrir(AppRoutes.settings),
                ),
                IconButton(
                  tooltip: t('Se déconnecter'),
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () => seDeconnecter(context, ref),
                ),
              ],
        contenu: (context) {
          final p =
              ref.watch(currentUserProvider).valueOrNull?.plateforme ?? {};
          bool peut(String x) => p.contains('proprietaire') || p.contains(x);
          return ListView(
            padding:
                margesPage(context, sousBarre: true, colonne: colonneConsole),
            children: [
              if (peut('facturation')) ...[
                const _Indicateurs(),
                const SizedBox(height: 24),
              ],
              _ATraiter(peut),
              if (peut('assistance')) ...[
                const SizedBox(height: 24),
                const EtatTechnique(),
              ],
              const SizedBox(height: 24),
              // Sur téléphone, la barre s'arrête à cinq destinations.
              if (peut('audit'))
                LigneDonnee(
                  icone: Icons.policy_rounded,
                  titre: t('Paramètres et audit'),
                  detail: t('Société, équipe, sécurité et journal'),
                  onTap: () => context.ouvrir(AppRoutes.consoleParametres),
                ),
            ],
          );
        },
      );
}

class _Indicateurs extends ConsumerWidget {
  const _Indicateurs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(_indicateursProvider);
    final jours = ref.watch(_periodeProvider);
    final devises = {
      for (final m in _montants())
        ...?(valeur.valueOrNull?.champ('${m.cle}.valeurs') as Map?)
            ?.keys
            .map((c) => '$c'),
    }.toList()
      ..sort();
    final devise = devises.contains(ref.watch(_deviseProvider))
        ? ref.watch(_deviseProvider)
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(spacing: 16, runSpacing: 8, children: [
          ChoixPastilles<int>(
            options: [
              (30, t('30 jours')),
              (90, t('90 jours')),
              (365, t('12 mois')),
            ],
            valeur: jours,
            onChange: (v) => ref.read(_periodeProvider.notifier).state = v,
          ),
          if (devises.length > 1)
            ChoixPastilles<String>(
              options: [
                ('', t('Toutes les devises')),
                for (final d in devises) (d, d),
              ],
              valeur: devise,
              onChange: (v) => ref.read(_deviseProvider.notifier).state = v,
            ),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          // Garde la place des tuiles pendant le premier calcul.
          height: valeur.hasValue ? null : 220,
          child: VueAsync(
            valeur: valeur,
            reessayer: () => ref.invalidate(_indicateursProvider),
            contenu: (f) => LayoutBuilder(
              builder: (context, c) {
                const espace = 12.0;
                Widget grille(int n, List<Widget> tuiles) => Wrap(
                      spacing: espace,
                      runSpacing: espace,
                      children: [
                        for (final w in tuiles)
                          SizedBox(
                              width: (c.maxWidth - espace * (n - 1)) / n,
                              child: w),
                      ],
                    );
                final echelle = MediaQuery.textScalerOf(context).scale(1);
                final large = c.maxWidth / echelle >= 760;
                final etroit = c.maxWidth / echelle < 300;
                return Column(children: [
                  grille(large ? 4 : (etroit ? 1 : 2), [
                    for (final i in _nombres())
                      _Tuile(i, f, valeur: f.texte('${i.cle}.valeur')),
                  ]),
                  const SizedBox(height: espace),
                  grille(large ? 3 : (etroit ? 1 : 2), [
                    for (final i in _montants())
                      _Tuile(i, f,
                          devise: devise,
                          valeur: parDevise(
                              _filtrer(f.champ('${i.cle}.valeurs'), devise)),
                          note: i.cle == 'montants.encaisse'
                              ? t('Période précédente : {montant}', {
                                  'montant': parDevise(_filtrer(
                                      f.champ('${i.cle}.avant'), devise))
                                })
                              : null),
                  ]),
                ]);
              },
            ),
          ),
        ),
      ],
    );
  }
}

Object? _filtrer(Object? valeurs, String devise) =>
    valeurs is! Map || devise.isEmpty
        ? valeurs
        : {
            if (valeurs.containsKey(devise)) devise: valeurs[devise],
          };

class _Tuile extends StatelessWidget {
  final _Indicateur i;
  final Fiche f;
  final String valeur, devise;
  final String? note;
  const _Tuile(this.i, this.f,
      {required this.valeur, this.devise = '', this.note});

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.all(14),
        onTap: () => ouvrirPanneau<void>(
            context,
            (_) => _Detail(i, [
                  for (final p in f.fiches('${i.cle}.liste'))
                    if (devise.isEmpty || p.texte('devise') == devise) p,
                ])),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(i.icone, size: 18, color: context.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(i.titre,
                    style: TextStyle(
                        fontSize: 12.5, color: context.textSecondaryColor)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(valeur,
                style: TextStyle(
                    fontSize: 19,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: context.textPrimaryColor)),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(note!,
                  style:
                      TextStyle(fontSize: 11.5, color: context.textHintColor)),
            ],
          ],
        ),
      );
}

/// Définition, source et pièces d'un indicateur.
class _Detail extends StatelessWidget {
  final _Indicateur i;
  final List<Fiche> pieces;
  const _Detail(this.i, this.pieces);

  @override
  Widget build(BuildContext context) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
        children: [
          TitreSection(i.titre,
              action: BoutonExport(
                nom: i.cle.replaceAll('.', '_'),
                colonnes: [t('Pièce'), t('Montant'), t('Devise'), t('Date')],
                lignes: () => [
                  for (final p in pieces)
                    [
                      p.texte('libelle'),
                      if (p.entierOuNul('montant') case final m?)
                        montantSaisie(m, p.texte('devise'))
                      else
                        '',
                      p.texte('devise'),
                      p.texte('le').split('T').first,
                    ],
                ],
              )),
          const SizedBox(height: 4),
          Text(i.definition,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: context.textSecondaryColor)),
          const SizedBox(height: 4),
          Text(t('Source : {source}', {'source': i.source}),
              style: TextStyle(fontSize: 12, color: context.textHintColor)),
          const SizedBox(height: 14),
          if (pieces.isEmpty)
            Text(t('Aucune pièce sur cette période.'),
                style: TextStyle(color: context.textSecondaryColor)),
          for (final p in pieces) ...[
            LigneDonnee(
              titre: p.texte('libelle'),
              detail: jourTexte(p.date('le')),
              valeur: p.entierOuNul('montant') == null
                  ? null
                  : montantTexte(p.entier('montant'), p.texte('devise')),
              onTap: () {
                Navigator.pop(context);
                context.ouvrir(i.versFacture
                    ? '${AppRoutes.consoleFacturation}/${p.id}'
                    : '${AppRoutes.consoleEtablissements}/${p.id}');
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      );
}

/// Ce qui attend une décision de l'équipe.
class _ATraiter extends ConsumerWidget {
  final bool Function(String) peut;
  const _ATraiter(this.peut);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = <AsyncValue<List<Fiche>>>[];
    List<Fiche> lire(String c, bool Function(Fiche) garde) {
      final v = ref.watch(consoleListeProvider(c));
      sources.add(v);
      return (v.valueOrNull ?? const []).where(garde).toList();
    }

    final facturation = peut('facturation');
    final demandes = facturation
        ? lire('demandes', (d) => d.texte('statut') == 'confirmee')
        : const <Fiche>[];
    final paiements = facturation
        ? lire('paiements', (p) => p.texte('statut') == 'declare')
        : const <Fiche>[];
    final bons = facturation
        ? lire('contrats', (c) => c.texte('bonCommande.statut') == 'transmis')
        : const <Fiche>[];
    final courriels = peut('etablissements')
        ? lire('courriels', (c) => c.texte('statut') == 'aEnvoyer')
        : const <Fiche>[];
    final tickets = peut('assistance')
        ? (ref.watch(consoleTicketsProvider).valueOrNull ?? const [])
            .where((x) => x.texte('statut') != 'resolu')
            .toList()
        : const <Fiche>[];
    final lignes = [
      (
        demandes,
        Icons.mark_email_unread_rounded,
        tn(demandes.length, '{n} demande d\'établissement à traiter',
            '{n} demandes d\'établissement à traiter'),
        AppRoutes.consoleOffres
      ),
      (
        paiements,
        Icons.fact_check_rounded,
        tn(paiements.length, '{n} virement à vérifier',
            '{n} virements à vérifier'),
        '${AppRoutes.consoleFacturation}?vue=paiements'
      ),
      (
        bons,
        Icons.assignment_turned_in_rounded,
        tn(bons.length, '{n} bon de commande à vérifier',
            '{n} bons de commande à vérifier'),
        '${AppRoutes.consoleOffres}?vue=contrats'
      ),
      (
        tickets,
        Icons.support_agent_rounded,
        tn(tickets.length, '{n} demande d\'assistance ouverte',
            '{n} demandes d\'assistance ouvertes'),
        AppRoutes.consoleAssistance
      ),
      (
        courriels,
        Icons.outgoing_mail,
        tn(courriels.length, '{n} message à transmettre',
            '{n} messages à transmettre'),
        '${AppRoutes.consoleParametres}?vue=messages'
      ),
    ].where((l) => l.$1.isNotEmpty).toList();
    final erreur = sources.where((s) => s.hasError).firstOrNull;
    return CarteListe(
      titre: t('À traiter'),
      vide: sources.any((s) => s.isLoading)
          ? t('Chargement')
          : t('Rien n\'attend votre décision.'),
      lignes: [
        if (erreur != null) BandeauErreur(messageErreur(erreur.error!)),
        for (final (_, icone, titre, route) in lignes)
          LigneDonnee(
              icone: icone, titre: titre, onTap: () => context.ouvrir(route)),
      ],
    );
  }
}
