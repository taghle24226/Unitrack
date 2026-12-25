import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/contexte_provider.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../models/user_model.dart';
import '../../auth/providers/session_provider.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'commun.dart';

// Missions confirmées : horaires réservés, accès comme vacataire et heures.

String libelleRattachement(String v) => switch (v) {
      'deja' => t('Déjà enseignant ici'),
      'aValider' => t('À valider par l\'établissement'),
      'invite' => t('Invitation envoyée'),
      'fait' => t('Accès vacataire ouvert'),
      'refuse' => t('Accès non accordé'),
      _ => '',
    };

/// Missions du côté ouvert.
class OngletMissions extends ConsumerWidget {
  const OngletMissions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cote = ref.watch(coteProvider);
    return ListeOnglet(
      liste: cote.recrute
          ? ListeReseau.missionsEtablissement
          : ListeReseau.mesMissions,
      cle: 'missions-${cote.name}',
      texte: (m) => '${m.texte('matiere')} ${autrePartie(m, cote)}',
      filtres: [
        Filtre(
            'statut',
            t('État'),
            [
              ('confirme', t('Confirmées')),
              ('annule', t('Annulées')),
              if (cote.recrute) ('aValider', t('Vacataires à valider')),
              ('heures', t('Heures à valider')),
            ],
            (m, v) => switch (v) {
                  'aValider' => m.texte('rattachement') == v &&
                      m.texte('statut') == 'confirme',
                  'heures' => m.textes('heuresAValider').isNotEmpty,
                  _ => m.texte('statut') == v,
                }),
      ],
      entete: [
        // Le relevé des heures revient à qui recrute, pas à l'administration.
        if (!cote.recrute || peutIci(ref, 'recrutement.publier'))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
                onPressed: () => context.ouvrir('${racineDe(cote)}/heures'),
                icon: const Icon(Icons.summarize_outlined, size: 18),
                label: Text(t('Relevé des heures du mois'))),
          ),
        const SizedBox(height: 14),
      ],
      ligne: (context, m) {
        final annule = m.texte('statut') == 'annule';
        final heures = m.textes('heuresAValider').length;
        return LigneDonnee(
          icone: annule
              ? Icons.event_busy_rounded
              : Icons.assignment_turned_in_outlined,
          titre: m.texte('matiere').isEmpty ? t('Mission') : m.texte('matiere'),
          detail: [
            autrePartie(m, cote),
            textePeriode(m.texte('du'), m.texte('au')),
          ].join(' · '),
          etiquettes: [
            Etiquette(annule ? t('Annulée') : t('Confirmée'),
                couleur: annule ? AppColors.danger : AppColors.success),
            if (!annule &&
                m.texte('rattachement') ==
                    (cote.recrute ? 'aValider' : 'invite'))
              Etiquette(
                  cote.recrute ? t('Vacataire à valider') : t('Accès à ouvrir'),
                  couleur: AppColors.amber),
            if (heures > 0)
              Etiquette(
                  tn(heures, '{n} séance à valider', '{n} séances à valider'),
                  couleur: AppColors.primary),
          ],
          onTap: () => context.ouvrir(routeMission(cote, m.id)),
        );
      },
      vide: EtatVide(
        icone: Icons.assignment_turned_in_outlined,
        titre: t('Aucune mission'),
        message: t(
            'Une mission apparaît ici quand les deux personnes ont accepté les mêmes horaires.'),
      ),
    );
  }
}

class MissionScreen extends ConsumerWidget {
  final String id;
  const MissionScreen({super.key, required this.id});

  Future<void> _annuler(BuildContext context) => ouvrirFormulaire(
        context,
        titre: t('Annuler cette mission ?'),
        message: t(
            'Les séances à venir sont retirées et l\'autre personne est prévenue. Le créneau n\'est pas remis en vente d\'office.'),
        champs: (_) => [
          ChampTexte('motif', t('Motif'), lignes: 2, max: 500),
        ],
        bouton: t('Annuler la mission'),
        danger: true,
        action: 'engagement.annuler',
        donnees: (v) => {'id': id, 'motif': v['motif']},
        succes: t('Mission annulée'),
      );

  Future<void> _vacataire(
      BuildContext context, WidgetRef ref, bool accepter) async {
    if (!await confirmer(context,
        titre: accepter
            ? t('Inviter comme enseignant vacataire ?')
            : t('Ne pas ouvrir d\'accès ?'),
        message: accepter
            ? t('L\'accès sera limité au rôle Enseignant et se fermera quinze jours après la mission. Aucun contrat n\'est créé.')
            : t('La mission reste confirmée, sans accès à votre établissement.'),
        action: accepter ? t('Inviter') : t('Ne pas ouvrir'))) {
      return;
    }
    if (context.mounted) {
      await agir(
          context,
          ref,
          'recrutement.vacataire',
          {'id': id, 'accepter': accepter},
          accepter ? t('Invitation envoyée') : t('Décision enregistrée'));
    }
  }

  Future<void> _rejoindre(BuildContext context, WidgetRef ref) async {
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    final contexte = ref.read(contexteProvider.notifier);
    final r = await agir(context, ref, 'engagement.rejoindre', {'id': id},
        t('Accès ouvert. Vous passez dans cet établissement.'));
    if (r != null && uid != null) {
      await contexte.ouvrir(uid, '${r['institutionId']}', UserRole.enseignant);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cote = ref.watch(coteProvider);
    final valeur = ref.watch(missionProvider(id));
    final admin = cote.recrute && peutIci(ref, 'membres.gerer');
    final publie = cote.recrute && peutIci(ref, 'recrutement.publier');
    final uid = ref.watch(currentUserProvider).valueOrNull?.uid ?? '';
    return PageDetail(
      titre: valeur.valueOrNull?.texte('matiere') ?? t('Mission'),
      accueil: racineDe(cote),
      valeur: valeur,
      reessayer: () => ref.invalidate(missionProvider(id)),
      absent: t('Cette mission n\'existe plus.'),
      contenu: (m) {
        final confirmee = m.texte('statut') == 'confirme';
        final acces = m.texte('rattachement');
        // Le recruteur du fil ; l'administration, elle, ne lit pas l'échange.
        final suivi = !cote.recrute ||
            ref.watch(filProvider(m.texte('filId'))).valueOrNull != null;
        final fin = DateTime.tryParse('${m.texte('au')}T23:59:59Z');
        final passee =
            fin != null && fin.isBefore(ref.watch(horlogeProvider)());
        return [
          if (!confirmee)
            BandeauInfo(
                [
                  t('Cette mission est annulée.'),
                  if (m.texte('motif').isNotEmpty) m.texte('motif'),
                ].join(' '),
                icone: Icons.event_busy_rounded),
          CarteInfos(
            titre: t('Mission confirmée'),
            lignes: [
              (
                cote.recrute ? t('Enseignant') : t('Établissement'),
                autrePartie(m, cote)
              ),
              ...lignesHoraires(m),
              (t('Façon d\'enseigner'), libelleModalite(m.texte('modalite'))),
              (t('Lieu'), m.texte('lieu')),
              if (confirmee) (t('Accès'), libelleRattachement(acces)),
            ],
            actions: [
              if (suivi)
                OutlinedButton.icon(
                    onPressed: () => context
                        .ouvrir('${racineDe(cote)}/fils/${m.texte('filId')}'),
                    icon: const Icon(Icons.forum_rounded, size: 18),
                    label: Text(t('Ouvrir la discussion'))),
              if (confirmee && suivi && !passee)
                OutlinedButton(
                    onPressed: () => _annuler(context),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: context.encre(AppColors.danger)),
                    child: Text(t('Annuler la mission'))),
            ],
          ),
          if (confirmee && !cote.recrute && acces == 'invite')
            CarteInfos(
              titre: t('Accès à l\'établissement'),
              lignes: [
                (
                  t('Invitation'),
                  t('{nom} vous ouvre l\'espace Enseignant le temps de la mission.',
                      {'nom': m.texte('etablissement')})
                ),
              ],
              actions: [
                BoutonAction(t('Rejoindre l\'établissement'),
                    () => _rejoindre(context, ref),
                    icone: Icons.login_rounded, principal: true),
              ],
            ),
          if (confirmee &&
              admin &&
              ['aValider', 'refuse'].contains(acces) &&
              m.texte('uid') != uid)
            CarteInfos(
              titre: t('Vacataire à valider'),
              lignes: [
                (
                  t('Décision'),
                  t('Elle revient à l\'administration, pas au recruteur. Elle n\'ouvre ni paie, ni contrat, ni dossier étudiant.')
                ),
              ],
              actions: [
                BoutonAction(t('Inviter'), () => _vacataire(context, ref, true),
                    icone: Icons.person_add_alt_rounded, principal: true),
                if (acces == 'aValider')
                  BoutonAction(t('Ne pas ouvrir d\'accès'),
                      () => _vacataire(context, ref, false)),
              ],
            ),
          if (!confirmee && !cote.recrute && !m.oui('libere') && !passee)
            CarteInfos(
              titre: t('Votre créneau'),
              lignes: [
                (
                  t('État'),
                  t('Il n\'est plus réservé, mais reste retiré de vos disponibilités tant que vous ne le remettez pas.')
                ),
              ],
              actions: [
                BoutonAction(
                    t('Remettre à disposition'),
                    () => agir(context, ref, 'engagement.liberer', {'id': id},
                        t('Créneau remis dans vos disponibilités')),
                    icone: Icons.event_available_rounded,
                    principal: true),
              ],
            ),
          if (!confirmee && publie && !passee)
            CarteInfos(
              titre: t('Remplacer cet enseignant'),
              lignes: [
                (
                  t('Aide'),
                  t('Un brouillon d\'offre urgente reprend les séances restantes. Vous le relisez avant de le publier.')
                ),
              ],
              actions: [
                BoutonAction(t('Chercher un remplaçant'), () async {
                  final r = await agir(
                      context, ref, 'recrutement.remplacer', {'id': id});
                  if (r != null && context.mounted) {
                    context.ouvrir(
                        '${AppRoutes.recrutement}/offres/${r['offreId']}');
                  }
                }, icone: Icons.bolt_rounded, principal: true),
              ],
            ),
          if (suivi) _Heures(m, cote),
        ];
      },
    );
  }
}

/// Séances d'une mission : l'enseignant déclare, l'établissement valide.
class _Heures extends ConsumerWidget {
  final Fiche m;
  final Cote cote;
  const _Heures(this.m, this.cote);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(heuresMissionProvider(m.id));
    final maintenant = ref.watch(horlogeProvider)();
    final jours = <String, List<SeanceMission>>{};
    for (final s in seancesDe(m)) {
      (jours[s.cle] ??= []).add(s);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TitreSection(t('Séances et heures')),
      const SizedBox(height: 10),
      VueAsync(
        valeur: valeur,
        reessayer: () => ref.invalidate(heuresMissionProvider(m.id)),
        contenu: (heures) {
          // Les séances à traiter d'abord, puis la prochaine à venir.
          final passes = [
            for (final e in jours.entries)
              if (!e.value.first.debut.isAfter(maintenant)) e,
          ].reversed.toList();
          final avenir = [
            if (m.texte('statut') == 'confirme')
              for (final e in jours.entries)
                if (e.value.first.debut.isAfter(maintenant)) e,
          ];
          if (passes.isEmpty && avenir.isEmpty) {
            return Text(t('Aucune séance.'));
          }
          return Column(children: [
            for (final e in passes) ...[
              _ligne(context, e, heures[e.key]),
              const SizedBox(height: 8),
            ],
            for (final e in avenir.take(8)) ...[
              LigneDonnee(
                icone: Icons.schedule_rounded,
                titre: dateLongue(e.value.first.debut),
                detail: _horaires(e.value),
                etiquettes: [
                  Etiquette(t('À venir'), couleur: AppColors.textHint),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (avenir.length > 8)
              Text(tn(avenir.length - 8, 'et {n} autre journée à venir',
                  'et {n} autres journées à venir')),
          ]);
        },
      ),
    ]);
  }

  static String _horaires(List<SeanceMission> l) =>
      l.map((s) => valeurLtr('${heure(s.debut)} – ${heure(s.fin)}')).join(', ');

  Widget _ligne(
      BuildContext context, MapEntry<String, List<SeanceMission>> e, Fiche? h) {
    final prevues =
        e.value.fold(0, (n, s) => n + s.fin.difference(s.debut).inMinutes);
    final valide = h?.oui('valide') ?? false;
    final corrections = h?.fiches('corrections') ?? const <Fiche>[];
    return LigneDonnee(
      icone: valide
          ? Icons.verified_rounded
          : h == null
              ? Icons.pending_actions_rounded
              : Icons.hourglass_bottom_rounded,
      titre: dateLongue(e.value.first.debut),
      detail: [
        _horaires(e.value),
        if (h != null)
          t('{duree} déclarées', {'duree': dureeTexte(h.entier('minutes'))}),
        if (h != null && h.texte('note').isNotEmpty) h.texte('note'),
        for (final c in corrections)
          t('corrigé depuis {duree} : {motif}', {
            'duree': dureeTexte(c.entier('minutes')),
            'motif': c.texte('motif')
          }),
      ].join(' · '),
      etiquettes: [
        if (valide)
          Etiquette(t('Validées'), couleur: AppColors.success)
        else if (h != null)
          Etiquette(t('À valider'), couleur: AppColors.amber)
        else
          Etiquette(t('Non déclarées'), couleur: AppColors.textHint),
      ],
      action: cote.recrute
          ? h == null
              ? null
              : TextButton(
                  onPressed: () => _valider(context, e.key, h),
                  child: Text(valide ? t('Corriger') : t('Valider')))
          : valide
              ? null
              : TextButton(
                  onPressed: () => _declarer(context, e.key, prevues, h),
                  child: Text(h == null ? t('Déclarer') : t('Modifier'))),
    );
  }

  Future<void> _declarer(
          BuildContext context, String jour, int prevues, Fiche? h) =>
      ouvrirFormulaire(
        context,
        titre: t('Heures effectuées'),
        message: t('Prévu : {duree}. Indiquez 0 si la séance n\'a pas eu lieu.',
            {'duree': dureeTexte(prevues)}),
        champs: (_) => [
          ChampNombre('minutes', t('Durée en minutes'),
              initiale: h?.entier('minutes') ?? prevues, max: 1440),
          ChampTexte('note', t('Note'),
              requis: false, max: 200, initiale: h?.texte('note') ?? ''),
        ],
        bouton: t('Déclarer'),
        action: 'engagement.heures',
        donnees: (v) => {
          'id': m.id,
          'date': jour,
          'minutes': v['minutes'],
          'note': v['note'],
        },
        succes: t('Heures déclarées'),
      );

  Future<void> _valider(BuildContext context, String jour, Fiche h) =>
      ouvrirFormulaire(
        context,
        titre: t('Valider les heures'),
        champs: (v) => [
          ChampNombre('minutes', t('Durée en minutes'),
              initiale: h.entier('minutes'), max: 1440),
          if (v['minutes'] != null && v['minutes'] != h.entier('minutes'))
            ChampTexte('motif', t('Motif de la correction'), max: 300),
        ],
        bouton: t('Valider'),
        action: 'engagement.heures.valider',
        donnees: (v) => {
          'id': m.id,
          'date': jour,
          'minutes': v['minutes'],
          'motif': v['motif'] ?? '',
        },
        succes: t('Heures validées'),
      );
}
