import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/widgets/dashboard_widgets.dart';

class DashboardScolariteScreen extends StatelessWidget {
  const DashboardScolariteScreen({super.key});

  @override
  Widget build(BuildContext context) => TableauDeBord(
        espace: 'Administration scolaire',
        badge: 'UniTrack · Scolarité',
        gradient: gradientScolarite,
        titreActions: 'Gestion académique',
        routeProfil: AppRoutes.profilScolarite,
        salutation: (u) => salutationDuMoment(u.prenom),
        sousTitre: (_) => 'Administration scolaire',
        actions: const [
          ActionAccueil(
              Icons.people_alt_rounded,
              'Étudiants',
              'Liste & gestion',
              AppColors.primaryGradient,
              AppRoutes.utilisateurs),
          ActionAccueil(Icons.tune_rounded, 'Config calcul',
              'Règles de notation', gradientViolet, AppRoutes.configCalcul),
          ActionAccueil(
              Icons.stars_rounded,
              'Crédits ECTS',
              'Gestion des crédits',
              AppColors.successGradient,
              AppRoutes.credits),
          ActionAccueil(
              Icons.publish_rounded,
              'Publier résultats',
              'Diffuser les notes',
              AppColors.accentGradient,
              AppRoutes.publierResultats),
          ActionAccueil(
              Icons.calendar_view_week_rounded,
              'Publier EDT',
              'Emplois du temps',
              AppColors.amberGradient,
              AppRoutes.publierEdt),
          ActionAccueil(Icons.analytics_rounded, 'Statistiques',
              "Vue d'ensemble", gradientTeal, AppRoutes.statistiques),
        ],
      );
}
