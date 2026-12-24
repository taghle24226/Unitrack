import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/absence_model.dart';
import '../../../models/matiere_model.dart';

String _seances(int n) => tn(n, '{n} séance', '{n} séances');

class AbsencesScreen extends ConsumerWidget {
  const AbsencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matieres = ref.watch(mesMatieresProvider);
    final absences = ref.watch(mesAbsencesProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Mes absences'),
          accueil: AppRoutes.dashboardEtudiant, verre: true),
      body: VueAsync(
        valeur: combiner([matieres, absences],
            () => (matieres.requireValue, absences.requireValue)),
        reessayer: () {
          ref.invalidate(mesMatieresProvider);
          ref.invalidate(mesAbsencesProvider);
        },
        contenu: (donnees) {
          final (liste, historique) = donnees;
          final annee = ref.watch(anneeEnCoursProvider);
          // Une matière redoublée ne reprend pas les absences de l'an passé.
          final toutes = historique.where((a) => a.anneeUniv == annee).toList();
          final justifiees = toutes.where((a) => a.justifiee).length;
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              BandeauPage(
                gradient: degrade(AppColors.danger),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t('Absences {annee}', {'annee': annee}),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13)),
                          Text(_seances(toutes.length),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 24,
                                  letterSpacing: -0.5)),
                        ],
                      ),
                    ),
                    Text(
                      '${tn(justifiees, '{n} justifiée', '{n} justifiées')}\n'
                      '${tn(toutes.length - justifiees, '{n} injustifiée', '{n} injustifiées')}',
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          height: 1.6,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TitreSection(t('Par matière')),
              const SizedBox(height: 12),
              if (liste.isEmpty)
                EtatVide(
                    icone: Icons.event_available_rounded,
                    titre: t('Aucune matière pour le moment')),
              for (final m in liste)
                _CarteAbsences(
                    m,
                    toutes.where((a) => a.matiereId == m.id).toList()
                      ..sort((a, b) => b.date.compareTo(a.date))),
            ],
          );
        },
      ),
    );
  }
}

class _CarteAbsences extends StatelessWidget {
  final MatiereModel matiere;
  final List<AbsenceModel> absences;
  const _CarteAbsences(this.matiere, this.absences);

  @override
  Widget build(BuildContext context) {
    final alerte = absences.length > 2;
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.zero,
      bordure: alerte ? AppColors.danger.withAlpha(90) : null,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          enabled: absences.isNotEmpty,
          leading: IconeMatiere(matiere),
          title: Text(matiere.nom,
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: context.textPrimaryColor)),
          subtitle: Text(
              absences.isEmpty
                  ? t('Aucune absence')
                  : [
                      _seances(absences.length),
                      if (alerte) t('à surveiller'),
                    ].join(' · '),
              style: TextStyle(
                  fontSize: 12,
                  color: alerte
                      ? context.encre(AppColors.danger)
                      : context.textSecondaryColor)),
          trailing: absences.isEmpty
              ? const Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 20)
              : null,
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            for (final a in absences)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(seanceDatee(a.date),
                          style: TextStyle(
                              fontSize: 13, color: context.textPrimaryColor)),
                    ),
                    Etiquette(a.justifiee ? t('Justifiée') : t('Injustifiée'),
                        couleur:
                            a.justifiee ? AppColors.success : AppColors.danger),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
