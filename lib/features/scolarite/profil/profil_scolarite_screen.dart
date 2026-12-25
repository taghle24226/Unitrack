import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/listes/liste_serveur.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/profil_widgets.dart';

class ProfilScolariteScreen extends ConsumerWidget {
  const ProfilScolariteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    int? compter(String role) => ref
        .watch(totalListeProvider(RequeteListe('members',
            filtres: const {'statut': 'actif'}, role: role)))
        .valueOrNull;
    final etudiants = compter('etudiant');
    final enseignants = compter('enseignant');
    final promos =
        ref.watch(filieresProvider).valueOrNull?.expand((f) => f.promos).length;
    return PageProfil(
      accueil: AppRoutes.dashboardScolarite,
      gradient: AppColors.violetGradient,
      badges: (_) => [t('Administration')],
      chiffres: [
        Compteur(
            label: t('Étudiants'),
            valeur: '${etudiants ?? '--'}',
            couleur: context.accentFond),
        Compteur(
            label: t('Enseignants'),
            valeur: '${enseignants ?? '--'}',
            couleur: AppColors.secondary),
        Compteur(
            label: t('Promotions'),
            valeur: '${promos ?? '--'}',
            couleur: AppColors.success),
      ],
      actions: [
        (
          icone: Icons.publish_rounded,
          label: t('Publier les résultats'),
          couleur: AppColors.accent,
          route: AppRoutes.publierResultats,
        ),
        (
          icone: Icons.stars_rounded,
          label: t('Gestion des crédits ECTS'),
          couleur: AppColors.success,
          route: AppRoutes.credits,
        ),
        (
          icone: Icons.tune_rounded,
          label: t('Configuration du calcul'),
          couleur: AppColors.secondary,
          route: AppRoutes.configCalcul,
        ),
      ],
    );
  }
}
