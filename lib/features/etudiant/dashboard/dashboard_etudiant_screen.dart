import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/providers/recherche_provider.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/dashboard_widgets.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/devoir_model.dart';
import '../../../models/promo.dart';
import '../../../models/resultat_model.dart';

class DashboardEtudiantScreen extends ConsumerWidget {
  const DashboardEtudiantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => TableauDeBord(
        sousTitre: (u) => Promo.de(u)?.label ?? u.niveau,
        principal: const [_ProchainCours(), _DevoirsUrgents()],
        suivi: const [_Evolution()],
        actions: [
          ActionAccueil(Icons.calendar_month_rounded, t('Emploi du temps'),
              AppRoutes.edt),
          ActionAccueil(
              Icons.forum_rounded, t('Discussions'), AppRoutes.chatList),
          ActionAccueil(
              Icons.search_rounded, t('Recherche'), AppRoutes.recherche),
          if (ref.watch(experimentalProvider.select((e) => e.assistant)))
            ActionAccueil(Icons.auto_stories_rounded,
                t('Assistant de révision'), AppRoutes.assistant),
          ActionAccueil(Icons.flag_rounded, t('Objectifs et simulation'),
              AppRoutes.prediction),
          ActionAccueil(Icons.workspace_premium_rounded, t('Bulletin'),
              AppRoutes.bulletin),
          ActionAccueil(
              Icons.event_busy_rounded, t('Mes absences'), AppRoutes.absences),
          ActionAccueil(
              Icons.menu_book_rounded, t('Mes matières'), AppRoutes.matieres),
          ActionAccueil(Icons.folder_shared_rounded, t('Mes démarches'),
              AppRoutes.demarches),
        ],
      );
}

class _ProchainCours extends ConsumerWidget {
  const _ProchainCours();

  @override
  Widget build(BuildContext context, WidgetRef ref) => CarteProchaineSeance(
        valeur: ref.watch(monProchainCoursProvider),
        titre: t('Prochain cours'),
        vide: t('Aucun cours prévu cette semaine'),
        onTap: () => context.ouvrir(AppRoutes.aujourdhui),
      );
}

class _DevoirsUrgents extends ConsumerWidget {
  const _DevoirsUrgents();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devoirs = ref.watch(devoirsARendreProvider);
    final maintenant = ref.read(horlogeProvider)();
    final noms = {
      for (final m in ref.watch(mesMatieresProvider).valueOrNull ?? const [])
        m.id: m.nom,
    };
    return SectionAccueil<DevoirModel>(
      titre: t('Devoirs à rendre'),
      compteur: devoirs.valueOrNull?.length,
      onLien: () => context.ouvrir(AppRoutes.devoirs),
      valeur: devoirs,
      vide: t('Tout est rendu. Rien d\'urgent.'),
      ligne: (d) {
        final retard = d.deadline.isBefore(maintenant);
        final urgent =
            d.deadline.difference(maintenant) < const Duration(hours: 48);
        return LigneAccueil(
          icone: retard ? Icons.error_rounded : Icons.assignment_rounded,
          couleur: retard
              ? AppColors.danger
              : urgent
                  ? AppColors.amber
                  : AppColors.primary,
          titre: d.titre,
          detail: [
            if (noms[d.matiereId] != null) noms[d.matiereId],
            retard
                ? t('en retard, prévu {date}', {'date': dateHeure(d.deadline)})
                : dansCombien(d.deadline, maintenant),
          ].join(' · '),
          onTap: () => context.ouvrir('/etudiant/devoirs/${d.id}/rendu'),
        );
      },
    );
  }
}

/// Moyenne provisoire comparée au dernier semestre publié.
class _Evolution extends ConsumerWidget {
  const _Evolution();

  static ResultatModel? _dernier(
      List<ResultatModel> resultats, String annee, String semestre) {
    final passes = [
      for (final r in resultats)
        if ((r.anneeUniv, r.semestre) != (annee, semestre)) r,
    ]..sort((a, b) =>
        '${b.anneeUniv}${b.semestre}'.compareTo('${a.anneeUniv}${a.semestre}'));
    return passes.firstOrNull;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(syntheseProvider).valueOrNull;
    final moyenne = s?.moyenne;
    final dernier = s == null
        ? null
        : _dernier(ref.watch(mesResultatsProvider).valueOrNull ?? const [],
            ref.watch(anneeEnCoursProvider), s.semestre);
    final ecart = moyenne == null || dernier == null
        ? null
        : moyenne - dernier.moyenneGenerale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitreSection(t('Mon évolution')),
        const SizedBox(height: 12),
        Carte(
          onTap: () => context.ouvrir(AppRoutes.notes),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  s == null
                      ? t('Moyenne provisoire')
                      : t('Moyenne provisoire · {semestre}',
                          {'semestre': t(Semestre.label(s.semestre))}),
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('${moyenne?.toStringAsFixed(1) ?? '--'}/20',
                      style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          fontFeatures: chiffresAlignes,
                          color: context.textPrimaryColor)),
                  if (ecart != null)
                    Etiquette(
                      valeurLtr(
                          '${ecart >= 0 ? '+' : '−'}${nombre(double.parse(ecart.abs().toStringAsFixed(1)))}'),
                      couleur: ecart >= 0 ? AppColors.success : AppColors.amber,
                      icone: ecart >= 0
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                    ),
                ],
              ),
              if (dernier != null) ...[
                const SizedBox(height: 4),
                Text(
                    t('{note} au dernier semestre publié ({periode})', {
                      'note': valeurLtr(
                          '${moyenneTexte(dernier.moyenneGenerale, seuil: dernier.seuilSemestre)}/20'),
                      'periode': '${dernier.semestre} ${dernier.anneeUniv}',
                    }),
                    style: TextStyle(
                        fontSize: 13, color: context.textSecondaryColor)),
              ],
              const Divider(height: 28),
              Row(children: [
                _chiffre(context, t('Crédits cumulés'),
                    '${s?.creditsCumules ?? '--'}'),
                _chiffre(context, t('Absences cette année'),
                    '${s?.absences ?? '--'}'),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chiffre(BuildContext context, String label, String valeur) =>
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(valeur,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFeatures: chiffresAlignes,
                    color: context.textPrimaryColor)),
            Text(label,
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor)),
          ],
        ),
      );
}
