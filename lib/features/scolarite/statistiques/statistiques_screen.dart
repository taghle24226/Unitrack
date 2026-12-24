import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

class StatistiquesScreen extends ConsumerWidget {
  const StatistiquesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etudiants = ref.watch(etudiantsProvider);
    final personnel = ref.watch(personnelProvider);
    final edts = ref.watch(tousLesEdtProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Statistiques'),
          accueil: AppRoutes.dashboardScolarite, verre: true),
      body: VueAsync(
        valeur: combiner(
            [etudiants, personnel, edts],
            () => (
                  etudiants.requireValue,
                  personnel.requireValue,
                  {for (final e in edts.requireValue) e.id},
                )),
        reessayer: () {
          ref.invalidate(etudiantsProvider);
          ref.invalidate(personnelProvider);
          ref.invalidate(tousLesEdtProvider);
        },
        contenu: (donnees) {
          final (inscrits, staff, publies) = donnees;
          final parPromo = <Promo, int>{};
          var sansPromo = 0;
          for (final u in inscrits) {
            final p = Promo.de(u);
            p == null ? sansPromo++ : parPromo[p] = (parPromo[p] ?? 0) + 1;
          }
          final maximum = parPromo.values.fold(1, (a, b) => a > b ? a : b);
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              Row(children: [
                Compteur(
                    label: t('Étudiants'),
                    valeur: '${inscrits.length}',
                    couleur: context.accentFond,
                    icone: Icons.school_rounded),
                const SizedBox(width: 10),
                Compteur(
                    label: t('Enseignants'),
                    valeur:
                        '${staff.where((u) => u.role == UserRole.enseignant).length}',
                    couleur: AppColors.secondary,
                    icone: Icons.person_rounded),
                const SizedBox(width: 10),
                Compteur(
                    label: t('À valider'),
                    valeur: '${staff.where((u) => !u.compteValide).length}',
                    couleur: AppColors.accent,
                    icone: Icons.pending_actions_rounded),
              ]),
              const SizedBox(height: 24),
              TitreSection(t('Étudiants par promotion')),
              const SizedBox(height: 12),
              for (final p in Promo.toutes)
                _Ligne(
                  promo: p,
                  nombre: parPromo[p] ?? 0,
                  part: (parPromo[p] ?? 0) / maximum,
                  edtPublie: publies.contains(p.id),
                ),
              if (sansPromo > 0)
                BandeauInfo(
                  tn(
                      sansPromo,
                      '{n} étudiant n\'a pas encore indiqué de promotion.',
                      '{n} étudiants n\'ont pas encore indiqué de promotion.'),
                  couleur: AppColors.amber,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  final Promo promo;
  final int nombre;
  final double part;
  final bool edtPublie;
  const _Ligne({
    required this.promo,
    required this.nombre,
    required this.part,
    required this.edtPublie,
  });

  @override
  Widget build(BuildContext context) => Carte(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(promo.label,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: context.textPrimaryColor)),
                ),
                Etiquette(edtPublie ? t('EDT publié') : t('EDT à publier'),
                    couleur: edtPublie ? AppColors.success : AppColors.amber),
                const SizedBox(width: 12),
                Text('$nombre',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.textPrimaryColor)),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: part,
                minHeight: 6,
                backgroundColor: context.accentFond.withAlpha(30),
                valueColor: AlwaysStoppedAnimation(context.accent),
              ),
            ),
          ],
        ),
      );
}
