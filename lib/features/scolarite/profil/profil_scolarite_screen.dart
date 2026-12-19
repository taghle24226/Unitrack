import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/profil_widgets.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

class ProfilScolariteScreen extends ConsumerWidget {
  const ProfilScolariteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etudiants = ref.watch(etudiantsProvider).valueOrNull;
    final personnel = ref.watch(personnelProvider).valueOrNull;
    final enseignants =
        personnel?.where((u) => u.role == UserRole.enseignant).length;
    final promos = etudiants?.map(Promo.de).nonNulls.toSet().length;
    return PageProfil(
      accueil: AppRoutes.dashboardScolarite,
      gradient: gradientScolarite,
      badges: (_) => const ['Administration'],
      chiffres: [
        Compteur(
            label: 'Étudiants',
            valeur: '${etudiants?.length ?? '--'}',
            couleur: AppColors.primary),
        Compteur(
            label: 'Enseignants',
            valeur: '${enseignants ?? '--'}',
            couleur: AppColors.secondary),
        Compteur(
            label: 'Promotions',
            valeur: '${promos ?? '--'}',
            couleur: AppColors.success),
      ],
      actions: const [
        (
          icone: Icons.publish_rounded,
          label: 'Publier les résultats',
          couleur: AppColors.accent,
          route: AppRoutes.publierResultats,
        ),
        (
          icone: Icons.stars_rounded,
          label: 'Gestion des crédits ECTS',
          couleur: AppColors.success,
          route: AppRoutes.credits,
        ),
        (
          icone: Icons.tune_rounded,
          label: 'Configuration du calcul',
          couleur: AppColors.secondary,
          route: AppRoutes.configCalcul,
        ),
      ],
    );
  }
}
