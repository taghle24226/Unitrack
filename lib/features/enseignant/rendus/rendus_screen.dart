import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/depot_widgets.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/rendu_model.dart';

class RendusScreen extends ConsumerStatefulWidget {
  const RendusScreen({super.key});

  @override
  ConsumerState<RendusScreen> createState() => _RendusScreenState();
}

class _RendusScreenState extends ConsumerState<RendusScreen> {
  StatutRendu _vue = StatutRendu.rendu;

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: barreApp(t('Rendus'),
            accueil: AppRoutes.dashboardEnseignant, verre: true),
        body: VueAsync(
          valeur: ref.watch(rendusEnseignantProvider),
          reessayer: () => ref.invalidate(rendusEnseignantProvider),
          contenu: (tous) {
            final groupes = <StatutRendu, List<RenduModel>>{};
            for (final r in tous) {
              (groupes[r.statut] ??= []).add(r);
            }
            int combien(StatutRendu s) => groupes[s]?.length ?? 0;
            final liste = groupes[_vue] ?? const <RenduModel>[];
            final echeances = ref.watch(echeancesProvider);
            return ListView(
              padding: margesPage(context, sousBarre: true),
              children: [
                ChoixPastilles<StatutRendu>(
                  options: [
                    (
                      StatutRendu.rendu,
                      t('À corriger ({aCorriger})',
                          {'aCorriger': combien(StatutRendu.rendu)})
                    ),
                    (
                      StatutRendu.corrige,
                      t('Corrigés ({corriges})',
                          {'corriges': combien(StatutRendu.corrige)})
                    ),
                    (
                      StatutRendu.aReprendre,
                      t('Retournés ({n})',
                          {'n': combien(StatutRendu.aReprendre)})
                    ),
                  ],
                  valeur: _vue,
                  onChange: (v) => setState(() => _vue = v),
                ),
                const SizedBox(height: 12),
                if (liste.isEmpty)
                  EtatVide(
                    icone: Icons.task_alt_rounded,
                    titre: switch (_vue) {
                      StatutRendu.corrige => t('Aucun rendu corrigé'),
                      StatutRendu.aReprendre => t('Aucun rendu retourné'),
                      _ => t('Aucun rendu à corriger'),
                    },
                  ),
                for (final r in liste)
                  Carte(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    onTap: () => context.ouvrir('/enseignant/rendus/${r.id}'),
                    child: Row(
                      children: [
                        Avatar(r.etudiantNom, rayon: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.etudiantNom,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: context.textPrimaryColor)),
                              Text(r.devoirTitre,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: context.textSecondaryColor)),
                              if (r.rendusAt != null)
                                Text(dateHeure(r.rendusAt!),
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: context.textHintColor)),
                            ],
                          ),
                        ),
                        EtiquetteCorrection(
                            etatTravail(
                                r,
                                echeances[r.devoirId] ?? DateTime(9999),
                                ref.watch(horlogeProvider)()),
                            note: r.note),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      );
}
