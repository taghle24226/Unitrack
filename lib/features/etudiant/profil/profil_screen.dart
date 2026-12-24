import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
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
      infos: (u) => [(t('Filière'), u.filiere), (t('Niveau'), u.niveau)],
      chiffres: [
        Compteur(
            label: t('Moyenne /20'),
            valeur: s?.moyenne?.toStringAsFixed(1) ?? '--',
            couleur: AppColors.primary),
        Compteur(
            label: t('Crédits ECTS'),
            valeur: '${s?.creditsCumules ?? '--'}',
            couleur: AppColors.success),
        Compteur(
            label: t('Absences'),
            valeur: '${s?.absences ?? '--'}',
            couleur: AppColors.danger),
      ],
      actions: [
        (
          icone: Icons.picture_as_pdf_rounded,
          label: t('Télécharger mon bulletin'),
          couleur: AppColors.primary,
          route: AppRoutes.bulletin,
        ),
        (
          icone: Icons.auto_graph_rounded,
          label: t('Simuler mes résultats'),
          couleur: AppColors.success,
          route: AppRoutes.simulateur,
        ),
      ],
    );
  }
}
