import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../auth/providers/session_provider.dart';
import '../../plateforme/assistance_console_screen.dart' show EchangesTicket;
import '../dossiers/dossiers.dart';

/// Annonces de la plateforme encore en cours.
final annoncesPlateformeProvider = Provider.autoDispose<List<Fiche>>((ref) {
  final admin = ref.watch(currentUserProvider
      .select((u) => u.valueOrNull?.roles.contains('administrateur') ?? false));
  if (!admin) return const [];
  final maintenant = ref.watch(horlogeProvider)();
  return [
    for (final a in ref
            .watch(dossiersEtabProvider(tous('annonces_plateforme')))
            .valueOrNull ??
        const <Fiche>[])
      if (a.date('jusquau')?.isAfter(maintenant) ?? true) a,
  ];
});

/// Échanges avec l'équipe UniTrack et accès de diagnostic.
class AssistanceScreen extends ConsumerWidget {
  const AssistanceScreen({super.key});

  Future<void> _repondre(BuildContext context, Fiche a, bool accorde) =>
      ouvrirFormulaire(
        context,
        titre: accorde ? t('Accorder cet accès ?') : t('Refuser cet accès ?'),
        message: accorde
            ? t('Pendant {n} heures, l\'équipe UniTrack voit des volumes et des réglages. Jamais les notes, les travaux ni les messages. Chaque consultation est inscrite au journal.',
                {'n': a.entier('heures')})
            : null,
        champs: (_) => const [],
        bouton: accorde ? t('Accorder') : t('Refuser'),
        danger: !accorde,
        action: 'support.repondre',
        donnees: (_) => {'demandeId': a.id, 'accorde': accorde},
        succes: t('Réponse enregistrée'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admin = ref
            .watch(currentUserProvider)
            .valueOrNull
            ?.roles
            .contains('administrateur') ??
        false;
    final annonces = ref.watch(annoncesPlateformeProvider);
    final acces = admin
        ? ref.watch(dossiersEtabProvider(tous('acces_support'))).valueOrNull ??
            const <Fiche>[]
        : const <Fiche>[];
    return PageListe(
      titre: t('Assistance'),
      accueil: AppRoutes.dashboardScolarite,
      boutonFlottant: FloatingActionButton.extended(
        onPressed: () => ouvrirFormulaire(
          context,
          titre: t('Contacter UniTrack'),
          message: t(
              'N\'écrivez pas de donnée personnelle d\'étudiant : décrivez le problème.'),
          champs: (_) => [
            ChampTexte('sujet', t('Sujet'), max: 150),
            ChampTexte('texte', t('Message'), max: 5000, lignes: 6),
            ChampChoix('priorite', t('Priorité'),
                initiale: 'normale',
                options: [
                  ('normale', t('Normale')),
                  ('haute', t('Haute')),
                ]),
          ],
          bouton: t('Envoyer'),
          action: 'ticket.ecrire',
          donnees: (v) => v,
          succes: t('Demande envoyée'),
        ),
        icon: const Icon(Icons.support_agent_rounded),
        label: Text(t('Nouvelle demande')),
      ),
      body: VueAsync(
        valeur: ref.watch(dossiersEtabProvider(tous('tickets'))),
        reessayer: () => ref.invalidate(dossiersEtabProvider(tous('tickets'))),
        contenu: (l) => ListeDonnees<Fiche>(
          cle: 'tickets',
          elements: l,
          entete: [
            for (final a in annonces) ...[
              BandeauInfo('${a.texte('titre')}\n${a.texte('texte')}',
                  icone: Icons.campaign_rounded,
                  couleur: a.texte('niveau') == 'incident'
                      ? AppColors.danger
                      : AppColors.teal),
              const SizedBox(height: 10),
            ],
            for (final a in acces)
              if (const ['demande', 'accorde'].contains(a.texte('statut'))) ...[
                CarteInfos(
                  titre: t('Accès de diagnostic'),
                  lignes: [
                    (t('Demandé par'), a.texte('email')),
                    (t('Motif'), a.texte('motif')),
                    (
                      t('Durée'),
                      tn(a.entier('heures'), '{n} heure', '{n} heures')
                    ),
                    (t('Expire le'), momentDe(a.date('expireLe'))),
                  ],
                  actions: [
                    if (a.texte('statut') == 'demande')
                      FilledButton(
                          onPressed: () => _repondre(context, a, true),
                          child: Text(t('Accorder'))),
                    OutlinedButton(
                        onPressed: () => _repondre(context, a, false),
                        child: Text(a.texte('statut') == 'demande'
                            ? t('Refuser')
                            : t('Retirer l\'accès'))),
                  ],
                ),
                const SizedBox(height: 12),
              ],
          ],
          texte: (x) => x.texte('sujet'),
          vide: EtatVide(
              icone: Icons.support_agent_rounded,
              titre: t('Aucune demande'),
              message: t('Écrivez-nous en cas de problème.')),
          ligne: (context, x) => LigneDonnee(
            icone: Icons.support_agent_rounded,
            titre: x.texte('sujet'),
            detail: momentDe(x.date('majLe')),
            etiquettes: [EtiquetteEtat(x.texte('statut'))],
            onTap: () => context.ouvrir('${AppRoutes.assistance}/${x.id}'),
          ),
        ),
      ),
    );
  }
}

class TicketScreen extends ConsumerWidget {
  final String id;
  const TicketScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageListe(
        titre: t('Demande d\'assistance'),
        accueil: AppRoutes.assistance,
        body: VueAsync(
          valeur: ref.watch(dossierEtabProvider('tickets/$id')),
          contenu: (x) => x == null
              ? EtatVide(
                  icone: Icons.support_agent_rounded,
                  titre: t('Demande introuvable'))
              : ListView(
                  padding: margesPage(context, sousBarre: true),
                  children: [
                    Text(x.texte('sujet'),
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimaryColor)),
                    const SizedBox(height: 8),
                    Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: EtiquetteEtat(x.texte('statut'))),
                    const SizedBox(height: 16),
                    EchangesTicket(
                        chemin:
                            'institutions/${ref.watch(institutionIdProvider)}/tickets/$id/echanges',
                        cotePlateforme: false),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: () => ouvrirFormulaire(
                        context,
                        titre: t('Répondre'),
                        champs: (_) => [
                          ChampTexte('texte', t('Message'),
                              max: 5000, lignes: 6),
                        ],
                        bouton: t('Envoyer'),
                        action: 'ticket.ecrire',
                        donnees: (v) => {'ticketId': id, 'texte': v['texte']},
                        succes: t('Réponse envoyée'),
                      ),
                      icon: const Icon(Icons.reply_rounded, size: 18),
                      label: Text(t('Répondre')),
                    ),
                  ],
                ),
        ),
      );
}
