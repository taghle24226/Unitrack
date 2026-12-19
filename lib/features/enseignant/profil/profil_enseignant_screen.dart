import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/profil_widgets.dart';

class ProfilEnseignantScreen extends ConsumerWidget {
  const ProfilEnseignantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matieres = ref.watch(matieresEnseignantProvider).valueOrNull;
    final cours = ref.watch(coursEnseignantProvider).valueOrNull;
    final rendus = ref.watch(rendusEnseignantProvider).valueOrNull;
    return PageProfil(
      accueil: AppRoutes.dashboardEnseignant,
      gradient: gradientTeal,
      badges: (_) => const ['Enseignant'],
      chiffres: [
        Compteur(
            label: 'Matières',
            valeur: '${matieres?.length ?? '--'}',
            couleur: AppColors.primary),
        Compteur(
            label: 'Cours',
            valeur: '${cours?.length ?? '--'}',
            couleur: AppColors.secondary),
        Compteur(
            label: 'Rendus',
            valeur: '${rendus?.length ?? '--'}',
            couleur: AppColors.success),
      ],
      actions: const [
        (
          icone: Icons.library_books_rounded,
          label: 'Mes matières et mes cours',
          couleur: AppColors.primary,
          route: AppRoutes.coursEnseignant,
        ),
        (
          icone: Icons.assignment_add,
          label: 'Créer un devoir',
          couleur: AppColors.accent,
          route: AppRoutes.creerDevoir,
        ),
        (
          icone: Icons.add_circle_rounded,
          label: 'Ajouter un cours',
          couleur: AppColors.success,
          route: AppRoutes.creerCours,
        ),
      ],
    );
  }
}
