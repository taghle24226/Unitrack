import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/utils/libelles.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/verre.dart';
import '../../models/fiche.dart';
import '../../services/auth_service.dart';
import 'console_commun.dart';

String libelleNiveau(String n) => switch (n) {
      'maintenance' => t('Maintenance'),
      'incident' => t('Incident'),
      _ => t('Information'),
    };

/// Demandes des établissements, annonces et accès d'assistance.
class AssistanceConsoleScreen extends ConsumerStatefulWidget {
  const AssistanceConsoleScreen({super.key});

  @override
  ConsumerState<AssistanceConsoleScreen> createState() =>
      _AssistanceConsoleScreenState();
}

class _AssistanceConsoleScreenState
    extends ConsumerState<AssistanceConsoleScreen> {
  String _vue = 'tickets';

  Future<void> _annoncer() async {
    final etabs = ref.read(consoleEtablissementsProvider).valueOrNull ?? [];
    await ouvrirFormulaire(
      context,
      titre: t('Publier une annonce'),
      message: t(
          'Elle est lue par les administrateurs des établissements, jamais par les étudiants.'),
      champs: (_) => [
        ChampChoix('niveau', t('Type'), initiale: 'info', options: [
          for (final n in ['info', 'maintenance', 'incident'])
            (n, libelleNiveau(n)),
        ]),
        ChampTexte('titre', t('Titre'), max: 150),
        ChampTexte('texte', t('Message'), max: 3000, lignes: 5),
        ChampNombre('jours', t('Affichée pendant (jours)'),
            initiale: 7, min: 1, max: 90),
        ChampPlusieurs('institutions', t('Destinataires'),
            requis: false,
            aide: t('Sans choix, tous les établissements actifs la reçoivent.'),
            options: [
              for (final e in etabs)
                if (e.texte('etat') == 'actif') (e.id, e.texte('nom')),
            ]),
      ],
      bouton: t('Publier'),
      action: 'plateforme.annonce',
      donnees: (v) => {
        ...v,
        'institutions': [...v['institutions']! as Set<String>]
      },
      succes: t('Annonce publiée'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tickets = _vue == 'tickets';
    // Garde le nom des établissements prêt pour les listes et l'annonce.
    final noms = {
      for (final e in ref.watch(consoleEtablissementsProvider).valueOrNull ??
          const <Fiche>[])
        e.id: e.texte('nom'),
    };
    final liste = ref.watch(
        tickets ? consoleTicketsProvider : consoleListeProvider('annonces'));
    return PageConsole(
      titre: t('Assistance'),
      boutonFlottant: FloatingActionButton.extended(
          onPressed: _annoncer,
          icon: const Icon(Icons.campaign_rounded),
          label: Text(t('Annonce'))),
      contenu: (context) => VueAsync(
        valeur: liste,
        reessayer: () {
          ref.invalidate(consoleTicketsProvider);
          ref.invalidate(consoleListeProvider('annonces'));
        },
        contenu: (l) => ListeDonnees<Fiche>(
          key: ValueKey(_vue),
          cle: 'console-$_vue',
          colonne: colonneConsole,
          elements: l,
          entete: [
            ChoixPastilles<String>(
              options: [
                ('tickets', t('Demandes')),
                ('annonces', t('Annonces')),
              ],
              valeur: _vue,
              onChange: (v) => setState(() => _vue = v),
            ),
            const SizedBox(height: 12),
          ],
          texte: (f) =>
              '${f.texte('sujet')} ${f.texte('titre')} ${f.texte('etablissement')}',
          filtres: [
            if (tickets) ...[
              Filtre(
                  'statut',
                  t('État'),
                  [
                    for (final s in ['ouvert', 'enCours', 'resolu'])
                      (s, etatAffiche(s).$1),
                  ],
                  (f, v) => f.texte('statut') == v),
              Filtre('priorite', t('Priorité'), [('haute', t('Haute'))],
                  (f, v) => f.texte('priorite') == v),
            ],
          ],
          vide: EtatVide(
              icone: tickets
                  ? Icons.support_agent_rounded
                  : Icons.campaign_rounded,
              titre: tickets
                  ? t('Aucune demande d\'assistance')
                  : t('Aucune annonce')),
          ligne: (context, f) => tickets
              ? LigneDonnee(
                  icone: Icons.support_agent_rounded,
                  titre: f.texte('sujet'),
                  detail: [
                    noms[f.id.split('/').first] ?? f.texte('etablissement'),
                    momentTexte(f.date('majLe')),
                  ].join(' · '),
                  etiquettes: [
                    EtiquetteEtat(f.texte('statut')),
                    if (f.texte('priorite') == 'haute')
                      Etiquette(t('Priorité haute'), couleur: AppColors.danger),
                  ],
                  onTap: () =>
                      context.ouvrir('${AppRoutes.consoleAssistance}/${f.id}'),
                )
              : LigneDonnee(
                  icone: Icons.campaign_rounded,
                  titre: f.texte('titre'),
                  detail: f.texte('texte'),
                  etiquettes: [
                    Etiquette(libelleNiveau(f.texte('niveau')),
                        couleur: f.texte('niveau') == 'incident'
                            ? AppColors.danger
                            : AppColors.teal),
                    Etiquette(
                        tn(f.textes('institutions').length, '{n} établissement',
                            '{n} établissements'),
                        couleur: AppColors.textHint),
                  ],
                  valeur: jourTexte(f.date('publieeLe')),
                ),
        ),
      ),
    );
  }
}

/// Échanges d'une demande, réponse, et accès de diagnostic.
class TicketConsoleScreen extends ConsumerWidget {
  final String inst, id;
  const TicketConsoleScreen({super.key, required this.inst, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final base = 'institutions/$inst/tickets/$id';
    return PageConsole(
      titre: t('Demande d\'assistance'),
      contenu: (context) => VueAsync(
        valeur: ref.watch(consoleFicheProvider(base)),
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
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    EtiquetteEtat(x.texte('statut')),
                    Etiquette(x.texte('etablissement'),
                        couleur: context.accentFond),
                  ]),
                  const SizedBox(height: 16),
                  EchangesTicket(
                      chemin: '$base/echanges', cotePlateforme: true),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => ouvrirFormulaire(
                      context,
                      titre: t('Répondre'),
                      champs: (_) => [
                        ChampTexte('texte', t('Message'), max: 5000, lignes: 6),
                        ChampChoix('statut', t('État après la réponse'),
                            initiale: 'enCours',
                            options: [
                              for (final s in ['enCours', 'resolu', 'ouvert'])
                                (s, etatAffiche(s).$1),
                            ]),
                      ],
                      bouton: t('Envoyer'),
                      action: 'plateforme.ticket',
                      donnees: (v) =>
                          {'institutionId': inst, 'ticketId': id, ...v},
                      succes: t('Réponse envoyée'),
                    ),
                    icon: const Icon(Icons.reply_rounded, size: 18),
                    label: Text(t('Répondre')),
                  ),
                  const SizedBox(height: 28),
                  _Acces(inst),
                ],
              ),
      ),
    );
  }
}

/// Fil d'une demande, commun à la console et à l'établissement.
class EchangesTicket extends ConsumerWidget {
  final String chemin;
  final bool cotePlateforme;
  const EchangesTicket(
      {super.key, required this.chemin, required this.cotePlateforme});

  @override
  Widget build(BuildContext context, WidgetRef ref) => VueAsync(
        valeur: ref.watch(consoleSousListeProvider(
            (chemin: chemin, tri: 'le', croissant: true))),
        contenu: (l) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final e in l) ...[
              Carte(
                padding: const EdgeInsets.all(14),
                rayon: 16,
                bordure:
                    e.oui('equipe') == cotePlateforme ? context.accent : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        [
                          e.oui('equipe')
                              ? t('Équipe UniTrack')
                              : t('Établissement'),
                          momentTexte(e.date('le')),
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 12, color: context.textSecondaryColor)),
                    const SizedBox(height: 6),
                    TexteLibre(e.texte('texte'),
                        style: TextStyle(
                            height: 1.45, color: context.textPrimaryColor)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
}

/// Accès temporaire de diagnostic : l'établissement l'accorde, il expire seul,
/// et chaque consultation est inscrite au journal.
class _Acces extends ConsumerWidget {
  final String inst;
  const _Acces(this.inst);

  Future<void> _diagnostic(BuildContext context, WidgetRef ref, Fiche a) async {
    try {
      final r = Fiche.reponse(await appelerServeur(
          context,
          ref,
          'plateforme.acces.diagnostic',
          {'institutionId': inst, 'demandeId': a.id}));
      if (!context.mounted) return;
      await ouvrirPanneau<void>(
        context,
        (context) => ListView(
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
          children: [
            CarteInfos(titre: t('Diagnostic technique'), lignes: [
              for (final e in (r.champ('volumes') as Map? ?? const {}).entries)
                ('${e.key}', '${e.value}'),
              (t('Fuseau horaire'), r.texte('calendrier.fuseau')),
              (t('Modules'), r.textes('modules').map(libelleModule).join(', ')),
              (t('Accès'), r.texte('acces')),
            ]),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final acces = ref
            .watch(consoleSousListeProvider((
              chemin: 'institutions/$inst/acces_support',
              tri: 'demandeLe',
              croissant: false
            )))
            .valueOrNull ??
        const <Fiche>[];
    return CarteListe(
      titre: t('Accès de diagnostic'),
      vide: t(
          'Aucun accès demandé. Sans l\'accord de l\'établissement, rien n\'est consultable.'),
      action: TextButton(
        onPressed: () => ouvrirFormulaire(
          context,
          titre: t('Demander un accès'),
          message: t(
              'L\'établissement décide. L\'accès montre des volumes et des réglages, jamais les notes ni les messages.'),
          champs: (_) => [
            ChampTexte('motif', t('Motif'), max: 1000, lignes: 3),
            ChampNombre('heures', t('Durée (heures)'),
                initiale: 4, min: 1, max: 72),
          ],
          bouton: t('Envoyer la demande'),
          action: 'plateforme.acces.demander',
          donnees: (v) => {'institutionId': inst, ...v},
          succes: t('Demande envoyée'),
        ),
        child: Text(t('Demander')),
      ),
      lignes: [
        for (final a in acces)
          LigneDonnee(
            icone: Icons.key_rounded,
            titre: a.texte('motif'),
            detail: [
              a.texte('email'),
              tn(a.entier('heures'), '{n} heure', '{n} heures'),
              if (a.date('expireLe') != null)
                t('expire le {date}',
                    {'date': momentTexte(a.date('expireLe'))}),
            ].join(' · '),
            etiquettes: [
              EtiquetteEtat(a.texte('statut') == 'demande'
                  ? 'enAttente'
                  : a.texte('statut')),
            ],
            onTap: a.texte('statut') == 'accorde'
                ? () => _diagnostic(context, ref, a)
                : null,
          ),
      ],
    );
  }
}
