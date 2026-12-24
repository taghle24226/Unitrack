import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/profil_widgets.dart';

class ProfilScreen extends ConsumerWidget {
  const ProfilScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(syntheseProvider).valueOrNull;
    return PageProfil(
      accueil: AppRoutes.dashboardEtudiant,
      gradient: AppColors.primaryGradient,
      badges: (u) => [u.filiere, u.niveau],
      infos: (u) => [('Filière', u.filiere), ('Niveau', u.niveau)],
      chiffres: [
        Compteur(
            label: 'Moyenne /20',
            valeur: s?.moyenne?.toStringAsFixed(1) ?? '--',
            couleur: AppColors.primary),
        Compteur(
            label: 'Crédits ECTS',
            valeur: '${s?.creditsCumules ?? '--'}',
            couleur: AppColors.success),
        Compteur(
            label: 'Absences',
            valeur: '${s?.absences ?? '--'}',
            couleur: AppColors.danger),
      ],
      actions: const [
        (
          icone: Icons.picture_as_pdf_rounded,
          label: 'Télécharger mon bulletin',
          couleur: AppColors.primary,
          route: AppRoutes.bulletin,
        ),
        (
          icone: Icons.auto_graph_rounded,
          label: 'Simuler mes résultats',
          couleur: AppColors.success,
          route: AppRoutes.simulateur,
        ),
      ],
    );
  }
}
