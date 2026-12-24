import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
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
  bool _corriges = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.bgColor,
        appBar: barreApp('Rendus', accueil: AppRoutes.dashboardEnseignant),
        body: VueAsync(
          valeur: ref.watch(rendusEnseignantProvider),
          reessayer: () => ref.invalidate(rendusEnseignantProvider),
          contenu: (tous) {
            final corriges =
                tous.where((r) => r.statut == StatutRendu.corrige).toList();
            final aCorriger =
                tous.where((r) => r.statut != StatutRendu.corrige).toList();
            final liste = _corriges ? corriges : aCorriger;
            final echeances = ref.watch(echeancesProvider);
            return ListView(
              padding: margesPage(context),
              children: [
                ChoixPastilles<bool>(
                  options: [
                    (false, 'À corriger (${aCorriger.length})'),
                    (true, 'Corrigés (${corriges.length})'),
                  ],
                  valeur: _corriges,
                  onChange: (v) => setState(() => _corriges = v),
                ),
                const SizedBox(height: 12),
                if (liste.isEmpty)
                  EtatVide(
                    icone: Icons.task_alt_rounded,
                    titre: _corriges
                        ? 'Aucun rendu corrigé'
                        : 'Aucun rendu à corriger',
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
                        if (r.statut == StatutRendu.corrige)
                          PastilleNote(r.note)
                        else
                          EtiquetteDepot(r, echeances[r.devoirId],
                              sinon: 'À corriger'),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      );
}
