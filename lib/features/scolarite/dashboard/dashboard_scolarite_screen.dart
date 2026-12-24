import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';
import '../../../services/conflits_edt.dart';

class DashboardScolariteScreen extends ConsumerWidget {
  const DashboardScolariteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comptes = ref.watch(comptesEnAttenteProvider);
    final conflits = ref.watch(conflitsProvider);
    final resultats = ref.watch(resultatsAVerifierProvider);
    return TableauDeBord(
      sousTitre: (_) => t('Espace scolarité'),
      principal: [
        SectionAccueil<UserModel>(
          titre: t('Comptes en attente'),
          compteur: comptes.valueOrNull?.length,
          onLien: () =>
              context.ouvrir('${AppRoutes.utilisateurs}?filtre=attente'),
          valeur: comptes,
          vide: t('Aucun compte à valider.'),
          ligne: (u) => LigneAccueil(
            icone: Icons.verified_user_rounded,
            couleur: AppColors.amber,
            titre: u.nomComplet.isEmpty ? u.email : u.nomComplet,
            detail: [
              u.role == UserRole.enseignant ? t('Enseignant') : t('Scolarité'),
              ilYA(u.createdAt),
            ].join(' · '),
            onTap: () =>
                context.ouvrir('${AppRoutes.utilisateurs}?filtre=attente'),
          ),
        ),
        SectionAccueil<ConflitEdt>(
          titre: t('Conflits de planning'),
          compteur: conflits.valueOrNull?.length,
          onLien: () => context.ouvrir(AppRoutes.publierEdt),
          valeur: conflits,
          iconeVide: Icons.event_available_rounded,
          vide: t('Aucun conflit de salle, d\'enseignant ou de promotion.'),
          ligne: (c) => LigneAccueil(
            icone: Icons.warning_amber_rounded,
            couleur: AppColors.danger,
            titre: titreConflit(c),
            detail: detailConflit(c),
            onTap: () => context.ouvrir(
                '${AppRoutes.publierEdt}?promo=${c.a.promoId}&jour=${c.a.jour}'),
          ),
        ),
      ],
      suivi: [
        SectionAccueil<ResultatsAVerifier>(
          titre: t('Résultats à vérifier'),
          compteur: resultats.valueOrNull?.length,
          onLien: () => context.ouvrir(AppRoutes.publierResultats),
          valeur: resultats,
          vide: t('Tous les résultats du semestre sont publiés.'),
          ligne: (r) {
            final interrompue = r.publication?.interrompue ?? false;
            return LigneAccueil(
              icone: interrompue
                  ? Icons.pending_rounded
                  : Icons.fact_check_rounded,
              couleur: interrompue ? AppColors.danger : AppColors.secondary,
              titre: '${r.promo.label} · ${t(Semestre.label(r.semestre))}',
              detail: interrompue
                  ? t('Publication inachevée, à reprendre')
                  : t('Aperçu à vérifier avant publication'),
              onTap: () => context.ouvrir('${AppRoutes.publierResultats}'
                  '?promo=${r.promo.id}&semestre=${r.semestre}'),
            );
          },
        ),
      ],
      actions: [
        ActionAccueil(
            Icons.people_alt_rounded, t('Comptes'), AppRoutes.utilisateurs),
        ActionAccueil(
            Icons.stars_rounded, t('Modules et crédits'), AppRoutes.credits),
        ActionAccueil(
            Icons.tune_rounded, t('Barème et poids'), AppRoutes.configCalcul),
        ActionAccueil(Icons.workspace_premium_rounded,
            t('Publier les résultats'), AppRoutes.publierResultats),
        ActionAccueil(Icons.calendar_view_week_rounded, t('Emplois du temps'),
            AppRoutes.publierEdt),
        ActionAccueil(
            Icons.analytics_rounded, t('Statistiques'), AppRoutes.statistiques),
      ],
    );
  }
}
