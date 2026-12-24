import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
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
      gradient: AppColors.tealGradient,
      badges: (_) => [t('Enseignant')],
      chiffres: [
        Compteur(
            label: t('Matières'),
            valeur: '${matieres?.length ?? '--'}',
            couleur: context.accentFond),
        Compteur(
            label: t('Cours'),
            valeur: '${cours?.length ?? '--'}',
            couleur: AppColors.secondary),
        Compteur(
            label: t('Rendus'),
            valeur: '${rendus?.length ?? '--'}',
            couleur: AppColors.success),
      ],
      actions: [
        (
          icone: Icons.library_books_rounded,
          label: t('Mes matières et mes cours'),
          couleur: context.accentFond,
          route: AppRoutes.coursEnseignant,
        ),
        (
          icone: Icons.assignment_add,
          label: t('Créer un devoir'),
          couleur: AppColors.accent,
          route: AppRoutes.creerDevoir,
        ),
        (
          icone: Icons.add_circle_rounded,
          label: t('Ajouter un cours'),
          couleur: AppColors.success,
          route: AppRoutes.creerCours,
        ),
      ],
    );
  }
}
