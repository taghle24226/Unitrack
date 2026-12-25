import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/matiere_model.dart';
import '../../../models/promo.dart';
import '../../../models/rendu_model.dart';

class DashboardEnseignantScreen extends ConsumerWidget {
  const DashboardEnseignantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prochaine = ref.watch(prochaineSeanceEnseignantProvider);
    final seance = prochaine.valueOrNull?.seance;
    final rendus = ref.watch(rendusACorrigerProvider);
    final cours = ref.watch(coursEnseignantProvider).valueOrNull ?? const [];
    return TableauDeBord(
      sousTitre: (_) => t('Espace enseignant'),
      principal: [
        CarteProchaineSeance(
          valeur: prochaine,
          titre: t('Prochaine séance'),
          vide: t('Aucune séance prévue cette semaine'),
          onTap: () => context.ouvrir(AppRoutes.edtEnseignant),
          actions: [
            if (seance != null && seance.estTdOuTp)
              BoutonHeros(
                  Icons.how_to_reg_rounded,
                  t('Faire l\'appel'),
                  () => context
                      .ouvrir('/enseignant/absences/${seance.matiereId}')),
          ],
        ),
        SectionAccueil<RenduModel>(
          titre: t('Rendus à corriger'),
          compteur: rendus.valueOrNull?.length,
          onLien: () => context.ouvrir(AppRoutes.rendus),
          valeur: rendus,
          vide: t('Aucun travail en attente de correction.'),
          ligne: (r) => LigneAccueil(
            icone: Icons.rate_review_rounded,
            couleur: AppColors.teal,
            titre: r.etudiantNom,
            detail: [
              r.devoirTitre,
              if (r.rendusAt != null) ilYA(r.rendusAt!),
            ].join(' · '),
            onTap: () => context.ouvrir('/enseignant/rendus/${r.id}'),
          ),
        ),
      ],
      suivi: [
        SectionAccueil<MatiereModel>(
          titre: t('Mes cours'),
          onLien: () => context.ouvrir(AppRoutes.coursEnseignant),
          valeur: ref.watch(matieresEnseignantProvider),
          maximum: 4,
          iconeVide: Icons.menu_book_rounded,
          vide: t(
              'Aucune matière ne vous est affectée. La scolarité s\'en charge.'),
          ligne: (m) {
            final siens = cours.where((c) => c.matiereId == m.id);
            final brouillons = siens.where((c) => c.statut.name == 'brouillon');
            return LigneAccueil(
              icone: Icons.menu_book_rounded,
              couleur: couleurPour(m.id),
              titre: m.nom,
              detail: [
                Promo.depuisId(m.promoId)?.label ?? m.promoId,
                tn(siens.length, '{n} cours', '{n} cours'),
                if (brouillons.isNotEmpty)
                  tn(brouillons.length, '{n} brouillon', '{n} brouillons'),
              ].join(' · '),
              onTap: () => context.ouvrir(AppRoutes.coursEnseignant),
            );
          },
        ),
      ],
      actions: [
        ActionAccueil(Icons.handshake_outlined, t('Opportunités'),
            AppRoutes.opportunites),
        ActionAccueil(
            Icons.menu_book_rounded, t('Mes cours'), AppRoutes.coursEnseignant),
        ActionAccueil(Icons.post_add_rounded, t('Ajouter un cours'),
            AppRoutes.creerCours),
        ActionAccueil(
            Icons.assignment_add, t('Créer un devoir'), AppRoutes.creerDevoir),
        ActionAccueil(Icons.edit_note_rounded, t('Saisir les notes'),
            AppRoutes.notesEnseignant),
        ActionAccueil(Icons.how_to_reg_rounded, t('Absences'),
            AppRoutes.absencesEnseignant),
        ActionAccueil(Icons.calendar_month_rounded, t('Mon planning'),
            AppRoutes.edtEnseignant),
        ActionAccueil(Icons.search_rounded, t('Recherche'),
            AppRoutes.rechercheEnseignant),
      ],
    );
  }
}
