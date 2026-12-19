import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/cours_model.dart';
import '../../../models/matiere_model.dart';
import '../../../models/promo.dart';
import '../../etudiant/matieres/matiere_detail_screen.dart' show DetailCours;
import 'creer_cours_screen.dart';

class CoursEnseignantScreen extends ConsumerStatefulWidget {
  const CoursEnseignantScreen({super.key});

  @override
  ConsumerState<CoursEnseignantScreen> createState() =>
      _CoursEnseignantScreenState();
}

class _CoursEnseignantScreenState extends ConsumerState<CoursEnseignantScreen>
    with SoumissionMixin {
  void _ouvrir(CoursModel cours) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: context.surfaceColor,
        builder: (_) => DetailCours(cours),
      );

  Future<void> _publier(CoursModel cours) async {
    if (!await confirmer(
      context,
      titre: 'Publier ce cours ?',
      message: '« ${cours.titre} » sera visible par les étudiants.',
      action: 'Publier',
    )) {
      return;
    }
    if (!mounted) return;
    await soumettre(() => ref.read(repositoryProvider).publierCours(cours.id),
        succes: 'Cours publié');
  }

  @override
  Widget build(BuildContext context) {
    final matieres = ref.watch(matieresEnseignantProvider);
    final cours = ref.watch(coursEnseignantProvider);
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: barreApp('Mes cours', accueil: AppRoutes.dashboardEnseignant),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.ouvrir(AppRoutes.creerCours),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Cours'),
      ),
      body: VueAsync(
        valeur: combiner([matieres, cours],
            () => (matieres.requireValue, cours.requireValue)),
        reessayer: () {
          ref.invalidate(matieresEnseignantProvider);
          ref.invalidate(coursEnseignantProvider);
        },
        contenu: (donnees) {
          final (liste, tous) = donnees;
          if (liste.isEmpty) return const AucuneMatiere();
          final marges = margesPage(context);
          return ListView(
            padding: marges.copyWith(bottom: marges.bottom + 72),
            children: [
              for (final m in liste)
                ..._section(m, [
                  for (final c in tous)
                    if (c.matiereId == m.id) c,
                ]),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(MatiereModel matiere, List<CoursModel> cours) => [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Row(
            children: [
              IconeMatiere(matiere),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(matiere.nom,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimaryColor)),
                    Text(
                        Promo.depuisId(matiere.promoId)?.label ??
                            matiere.promoId,
                        style: TextStyle(
                            fontSize: 12, color: context.textSecondaryColor)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (cours.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text('Aucun cours pour cette matière.',
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
          ),
        for (final c in cours)
          Carte(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onTap: () => _ouvrir(c),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.titre,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: context.textPrimaryColor)),
                      Text(dateCourte(c.createdAt),
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondaryColor)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (c.statut == StatutCours.publie)
                  const Etiquette('Publié', couleur: AppColors.success)
                else
                  TextButton(
                    onPressed: envoi ? null : () => _publier(c),
                    child: const Text('Publier'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
      ];
}
