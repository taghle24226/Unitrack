import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/ui.dart';

class DashboardEtudiantScreen extends ConsumerWidget {
  const DashboardEtudiantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(l10nProvider);
    return TableauDeBord(
      espace: 'Espace étudiant',
      badge: 'UniTrack',
      gradient: AppColors.primaryGradient,
      titreActions: l10n.quickActions,
      labelProfil: l10n.profil,
      routeProfil: AppRoutes.profil,
      salutation: (u) => l10n.greeting(u.prenom),
      sousTitre: (u) => '${u.filiere} · ${u.niveau}',
      entete: const _Chiffres(),
      navigationBasse: _NavigationBasse(l10n: l10n),
      actions: [
        ActionAccueil(Icons.book_rounded, l10n.mySubjects, 'Cours & ressources',
            AppColors.primaryGradient, AppRoutes.matieres),
        ActionAccueil(Icons.assignment_rounded, l10n.myAssignments, 'À rendre',
            AppColors.accentGradient, AppRoutes.devoirs),
        ActionAccueil(Icons.calendar_month_rounded, l10n.schedule,
            'Semaine en cours', AppColors.successGradient, AppRoutes.edt),
        ActionAccueil(Icons.chat_bubble_rounded, l10n.chat,
            'Chat & discussions', gradientViolet, AppRoutes.chatList),
        ActionAccueil(Icons.grade_rounded, l10n.myGrades, 'Résultats',
            AppColors.amberGradient, AppRoutes.notes),
        ActionAccueil(Icons.picture_as_pdf_rounded, l10n.bulletin,
            'Relevé de notes', gradientTeal, AppRoutes.bulletin),
        ActionAccueil(Icons.location_off_rounded, l10n.myAbsences,
            'Suivi présences', gradientRouge, AppRoutes.absences),
        ActionAccueil(Icons.auto_graph_rounded, l10n.prediction,
            'Simuler mes notes', gradientVert, AppRoutes.prediction),
      ],
    );
  }
}

class _Chiffres extends ConsumerWidget {
  const _Chiffres();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(l10nProvider);
    final s = ref.watch(syntheseProvider).valueOrNull;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: CarteChiffre(
            label: l10n.average,
            valeur: '${s?.moyenne?.toStringAsFixed(1) ?? '--'}/20',
            icone: Icons.trending_up_rounded,
            gradient: AppColors.primaryGradient,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: CarteChiffre(
            label: l10n.credits,
            valeur: '${s?.creditsCumules ?? '--'}',
            icone: Icons.workspace_premium_rounded,
            gradient: AppColors.successGradient,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: CarteChiffre(
            label: l10n.myAbsences,
            valeur: '${s?.absences ?? '--'}',
            icone: Icons.event_busy_rounded,
            gradient: AppColors.accentGradient,
          ),
        ),
      ],
    );
  }
}

class _NavigationBasse extends StatelessWidget {
  final AppLocalizations l10n;
  const _NavigationBasse({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_rounded, 'Accueil', null),
      (Icons.book_rounded, l10n.mySubjects, AppRoutes.matieres),
      (Icons.grade_rounded, l10n.myGrades, AppRoutes.notes),
      (Icons.assignment_rounded, l10n.myAssignments, AppRoutes.devoirs),
      (Icons.person_rounded, l10n.profil, AppRoutes.profil),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(top: BorderSide(color: context.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              for (final (icone, label, route) in items)
                Expanded(
                  child: Semantics(
                    selected: route == null,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => route == null
                          ? PrimaryScrollController.maybeOf(context)?.animateTo(
                              0,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut)
                          : context.ouvrir(route),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: route == null
                              ? AppColors.primary
                                  .withAlpha(context.isDark ? 45 : 18)
                              : null,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icone,
                                size: 22,
                                color: route == null
                                    ? AppColors.primary
                                    : context.textHintColor),
                            const SizedBox(height: 2),
                            Text(label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: route == null
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                    color: route == null
                                        ? AppColors.primary
                                        : context.textHintColor)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
