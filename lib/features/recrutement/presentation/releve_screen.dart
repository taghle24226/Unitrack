import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';
import '../../charge/application/charge_providers.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../../charge/presentation/heures_widgets.dart' show SelecteurMois;
import '../application/recrutement_providers.dart';
import 'commun.dart';

/// Heures de vacation d'un mois : déclarées, validées, corrigées.
class ReleveScreen extends ConsumerWidget {
  const ReleveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cote = ref.watch(coteProvider);
    final mois = CalendrierUniversitaire.cleJour(ref.watch(moisHeuresProvider))
        .substring(0, 7);
    final valeur = ref.watch(releveProvider(mois));
    final lignes = valeur.valueOrNull?.fiches('lignes') ?? const <Fiche>[];
    return PageListe(
      titre: t('Heures de vacation'),
      accueil: racineDe(cote),
      actions: [
        if (lignes.isNotEmpty)
          BoutonExport(
            nom: 'vacations-$mois',
            colonnes: [
              t('Date'),
              if (cote.recrute) t('Enseignant'),
              t('Matière'),
              t('Minutes prévues'),
              t('Minutes déclarées'),
              t('Validées'),
              t('Corrections'),
              t('Note'),
            ],
            lignes: () => [
              for (final h in lignes)
                [
                  h.texte('date'),
                  if (cote.recrute) h.texte('enseignant'),
                  h.texte('matiere'),
                  h.entier('prevues'),
                  h.entier('minutes'),
                  h.oui('valide') ? t('oui') : t('non'),
                  h
                      .fiches('corrections')
                      .map(
                          (c) => '${c.entier('minutes')} : ${c.texte('motif')}')
                      .join(' ; '),
                  h.texte('note'),
                ],
            ],
          ),
      ],
      body: ListView(
        padding: margesPage(context, sousBarre: true),
        children: [
          const SelecteurMois(),
          const SizedBox(height: 10),
          VueAsync(
            valeur: valeur,
            reessayer: () => ref.invalidate(releveProvider(mois)),
            contenu: (r) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CarteInfos(lignes: [
                    (
                      t('Heures validées'),
                      dureeTexte(r.entier('minutesValidees'))
                    ),
                    (
                      t('En attente de validation'),
                      dureeTexte(r.entier('minutesEnAttente'))
                    ),
                  ]),
                  const SizedBox(height: 14),
                  if (r.fiches('lignes').isEmpty)
                    EtatVide(
                        icone: Icons.timer_outlined,
                        titre: t('Aucune heure ce mois-ci')),
                  for (final h in r.fiches('lignes')) ...[
                    LigneDonnee(
                      icone: h.oui('valide')
                          ? Icons.verified_rounded
                          : Icons.hourglass_bottom_rounded,
                      titre: cote.recrute
                          ? h.texte('enseignant')
                          : h.texte('matiere'),
                      detail: [
                        if (DateTime.tryParse(h.texte('date')) case final d?)
                          dateLongue(d),
                        if (cote.recrute) h.texte('matiere'),
                      ].join(' · '),
                      valeur: dureeTexte(h.entier('minutes')),
                      etiquettes: [
                        Etiquette(
                            h.oui('valide') ? t('Validées') : t('À valider'),
                            couleur: h.oui('valide')
                                ? AppColors.success
                                : AppColors.amber),
                      ],
                      onTap: () => context
                          .ouvrir(routeMission(cote, h.texte('engagementId'))),
                    ),
                    const SizedBox(height: 8),
                  ],
                ]),
          ),
        ],
      ),
    );
  }
}
