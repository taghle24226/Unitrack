import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../services/auth_service.dart';
import '../application/charge_providers.dart';
import '../domain/bilan_heures.dart';
import '../domain/charge_enseignants.dart';
import 'heures_widgets.dart';

/// L'enseignant déclare ses séances et ses indisponibilités.
class MesHeuresScreen extends ConsumerWidget {
  const MesHeuresScreen({super.key});

  Future<void> _declarer(
      BuildContext context, WidgetRef ref, SeanceTenue s, String statut) async {
    final donnees = {
      'promoId': s.promoId,
      'seanceId': s.seance.id,
      'date': s.jour,
      'statut': statut,
    };
    if (statut == 'annulee') {
      await ouvrirFormulaire(context,
          titre: t('Séance annulée'),
          message: '${s.seance.matiere} · ${dateLongue(s.prevue.debut)}',
          champs: (_) => [
                ChampTexte('motif', t('Motif'),
                    requis: false,
                    aide:
                        t('Lu par la scolarité. N\'y mettez rien de médical.')),
              ],
          bouton: t('Déclarer annulée'),
          action: 'heures.declarer',
          donnees: (v) => {...donnees, 'motif': v['motif'] ?? ''},
          succes: t('Séance déclarée'));
      return;
    }
    try {
      await appelerServeur(context, ref, 'heures.declarer', donnees);
      if (context.mounted) afficherMessage(context, t('Séance déclarée'));
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
  }

  Future<void> _poser(BuildContext context, WidgetRef ref,
      List<Map<String, dynamic>> plages) async {
    try {
      await appelerServeur(
          context, ref, 'indisponibilites.enregistrer', {'plages': plages});
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
  }

  Future<void> _ajouter(BuildContext context, List<Fiche> actuelles) =>
      ouvrirFormulaire(context,
          titre: t('Je ne suis pas disponible'),
          message: t(
              'La scolarité voit seulement l\'horaire quand elle désigne un surveillant. Aucun motif n\'est demandé.'),
          champs: (v) => [
                ChampChoix('quand', t('Répétition'),
                    initiale: 'semaine',
                    options: [
                      ('semaine', t('Chaque semaine')),
                      ('date', t('Une seule date')),
                    ]),
                if (v['quand'] == 'date')
                  ChampDate('date', t('Jour'))
                else
                  ChampChoix('jour', t('Jour'), options: [
                    for (var j = 0; j < 7; j++) ('$j', nomJour(j)),
                  ]),
                ChampTexte('debut', t('Début'), max: 5, initiale: '08:00'),
                ChampTexte('fin', t('Fin'), max: 5, initiale: '12:00'),
              ],
          bouton: t('Enregistrer'),
          action: 'indisponibilites.enregistrer',
          donnees: (v) => {
                'plages': [
                  for (final p in actuelles) p.donnees,
                  {
                    if (v['quand'] == 'date')
                      'date': v['date']
                    else
                      'jour': int.parse('${v['jour']}'),
                    'debut': '${v['debut']}'.trim(),
                    'fin': '${v['fin']}'.trim(),
                  },
                ],
              },
          succes: t('Indisponibilité enregistrée'));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bilan = ref.watch(monBilanProvider);
    final plages = ref.watch(mesIndisponibilitesProvider);
    final maintenant = ref.watch(horlogeProvider)();
    return PageListe(
      titre: t('Mes heures'),
      accueil: AppRoutes.dashboardEnseignant,
      actions: [
        BoutonExport(
          nom: 'mes-heures',
          colonnes: [
            t('Jour'), t('Horaire'), t('Matière'), t('Promotion'), //
            t('Déclaration'), t('Minutes'), t('Validée'),
          ],
          lignes: () => [
            for (final s in bilan.valueOrNull?.seances ?? const <SeanceTenue>[])
              [
                s.jour,
                '${s.seance.heure} – ${s.seance.fin}',
                s.seance.matiere,
                s.promoId.replaceAll('_', ' '),
                _libelle(s.declaration),
                s.declaration?.entier('minutes') ?? '',
                s.declaration?.oui('valide') == true ? t('Oui') : t('Non'),
              ],
          ],
        ),
      ],
      body: VueAsync(
        valeur: bilan,
        reessayer: () => ref.invalidate(monBilanProvider),
        contenu: (b) => ListView(
          padding: margesPage(context),
          children: [
            const SelecteurMois(),
            const SizedBox(height: 10),
            CarteInfos(lignes: lignesBilan(b)),
            const SizedBox(height: 18),
            TitreSection(t('Séances du mois')),
            const SizedBox(height: 10),
            if (b.seances.isEmpty)
              EtatVide(
                  icone: Icons.event_available_rounded,
                  titre: t('Aucune séance ce mois-ci'),
                  message: t(
                      'Les séances viennent du planning publié par la scolarité.')),
            for (final s in b.seances) ...[
              LigneDonnee(
                icone: Icons.event_note_rounded,
                titre: s.seance.matiere,
                detail:
                    '${dateLongue(s.prevue.debut)} · ${s.seance.heure} – ${s.seance.fin}',
                etiquettes: [
                  if (s.declaration case final d?) ...[
                    Etiquette(
                        d.texte('statut') == 'annulee'
                            ? t('Annulée')
                            : dureeTexte(d.entier('minutes')),
                        couleur: d.texte('statut') == 'annulee'
                            ? AppColors.danger
                            : AppColors.success),
                    if (d.oui('valide'))
                      Etiquette(t('Validée'), couleur: AppColors.indigo),
                  ] else if (s.prevue.debut.isAfter(maintenant))
                    Etiquette(t('À venir'), couleur: AppColors.textHint)
                  else
                    Etiquette(t('À déclarer'), couleur: AppColors.amber),
                ],
                action: s.declaration?.oui('valide') == true
                    ? null
                    : PopupMenuButton<String>(
                        tooltip: t('Déclarer'),
                        icon: const Icon(Icons.more_vert_rounded),
                        onSelected: (v) => _declarer(context, ref, s, v),
                        itemBuilder: (_) => [
                          if (!s.prevue.debut.isAfter(maintenant))
                            PopupMenuItem(
                                value: 'assuree',
                                child: Text(t('Séance assurée'))),
                          PopupMenuItem(
                              value: 'annulee',
                              child: Text(t('Séance annulée'))),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 14),
            TitreSection(t('Mes indisponibilités'),
                action: TextButton(
                    onPressed: plages.hasValue
                        ? () => _ajouter(context, plages.requireValue)
                        : null,
                    child: Text(t('Ajouter')))),
            const SizedBox(height: 8),
            if (plages.valueOrNull?.isEmpty ?? false)
              Text(t('Aucune. Sans indication, la scolarité ne sait pas si vous êtes libre.'),
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor)),
            for (final p in plages.valueOrNull ?? const <Fiche>[]) ...[
              LigneDonnee(
                icone: Icons.event_busy_rounded,
                titre: p.texte('date').isEmpty
                    ? nomJour(p.entier('jour'))
                    : dateCourte(DateTime.parse(p.texte('date'))),
                detail: '${p.texte('debut')} – ${p.texte('fin')}',
                action: IconButton(
                    tooltip: t('Retirer'),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => _poser(context, ref, [
                          for (final x in plages.requireValue)
                            if (!identical(x, p)) x.donnees,
                        ])),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  static String _libelle(Fiche? d) => switch (d?.texte('statut')) {
        'assuree' => t('Assurée'),
        'annulee' => t('Annulée'),
        _ => '',
      };
}
