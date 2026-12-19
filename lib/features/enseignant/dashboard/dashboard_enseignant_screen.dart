import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/widgets/dashboard_widgets.dart';

class DashboardEnseignantScreen extends StatelessWidget {
  const DashboardEnseignantScreen({super.key});

  @override
  Widget build(BuildContext context) => TableauDeBord(
        espace: 'Espace enseignant',
        badge: 'UniTrack · Enseignant',
        gradient: gradientTeal,
        titreActions: 'Mes actions',
        routeProfil: AppRoutes.profilEnseignant,
        salutation: (u) => salutationDuMoment(u.prenom),
        sousTitre: (_) => 'Espace enseignant',
        actions: const [
          ActionAccueil(Icons.calendar_month_rounded, 'Mon planning',
              'Emploi du temps', gradientTeal, AppRoutes.edtEnseignant),
          ActionAccueil(
              Icons.library_books_rounded,
              'Mes matières',
              'Voir mes cours',
              AppColors.primaryGradient,
              AppRoutes.coursEnseignant),
          ActionAccueil(
              Icons.add_circle_rounded,
              'Ajouter un cours',
              'Créer du contenu',
              AppColors.successGradient,
              AppRoutes.creerCours),
          ActionAccueil(
              Icons.assignment_add,
              'Créer un devoir',
              'Nouvelle évaluation',
              AppColors.accentGradient,
              AppRoutes.creerDevoir),
          ActionAccueil(
              Icons.edit_note_rounded,
              'Saisir les notes',
              'Corriger & noter',
              AppColors.amberGradient,
              AppRoutes.notesEnseignant),
          ActionAccueil(
              Icons.how_to_reg_rounded,
              'Absences',
              'Gérer les présences',
              gradientRouge,
              AppRoutes.absencesEnseignant),
          ActionAccueil(Icons.rate_review_rounded, 'Corriger rendus',
              'Travaux remis', gradientViolet, AppRoutes.rendus),
        ],
      );
}
