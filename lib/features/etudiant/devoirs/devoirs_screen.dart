import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/depot_widgets.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/devoir_model.dart';
import '../../../models/rendu_model.dart';

/// Un devoir est urgent dans les deux jours qui précèdent l'échéance.
bool estUrgent(DevoirModel devoir, DateTime maintenant) =>
    devoir.deadline.difference(maintenant) < const Duration(days: 2);

class DevoirsScreen extends ConsumerWidget {
  const DevoirsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devoirs = ref.watch(mesDevoirsProvider);
    final rendus = ref.watch(mesRendusProvider);
    final noms = {
      for (final m in ref.watch(mesMatieresProvider).valueOrNull ?? const [])
        m.id: m.nom as String,
    };
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Devoirs'),
          accueil: AppRoutes.dashboardEtudiant, verre: true),
      body: VueAsync(
        valeur: combiner([devoirs, rendus],
            () => (devoirs.requireValue, rendus.requireValue)),
        reessayer: () {
          ref.invalidate(mesDevoirsProvider);
          ref.invalidate(mesRendusProvider);
        },
        contenu: (donnees) {
          final (liste, mesRendus) = donnees;
          if (liste.isEmpty) {
            return EtatVide(
              icone: Icons.assignment_turned_in_rounded,
              titre: t('Aucun devoir'),
              message: t('Les devoirs de votre promotion apparaîtront ici.'),
            );
          }
          final parDevoir = {for (final r in mesRendus) r.devoirId: r};
          final maintenant = DateTime.now();
          final aRendre =
              liste.where((d) => !estFait(parDevoir[d.id])).toList();
          final faits = liste.where((d) => estFait(parDevoir[d.id])).toList();
          Widget carte(DevoirModel d) => _DevoirCard(
                devoir: d,
                rendu: parDevoir[d.id],
                matiere: noms[d.matiereId] ?? '',
                maintenant: maintenant,
              );
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              Row(
                children: [
                  Compteur(
                      label: t('À rendre'),
                      valeur: '${aRendre.length}',
                      couleur: AppColors.accent),
                  const SizedBox(width: 10),
                  Compteur(
                      label: t('Rendus'),
                      valeur: '${faits.length}',
                      couleur: AppColors.success),
                  const SizedBox(width: 10),
                  Compteur(
                      label: t('Urgents'),
                      valeur:
                          '${aRendre.where((d) => estUrgent(d, maintenant)).length}',
                      couleur: AppColors.danger),
                ],
              ),
              if (aRendre.isNotEmpty) ...[
                const SizedBox(height: 20),
                TitreSection(t('À rendre')),
                const SizedBox(height: 10),
                for (final d in aRendre) carte(d),
              ],
              if (faits.isNotEmpty) ...[
                const SizedBox(height: 16),
                TitreSection(t('Déjà rendus')),
                const SizedBox(height: 10),
                for (final d in faits) carte(d),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Un travail retourné par l'enseignant est de nouveau à rendre.
bool estFait(RenduModel? r) => r != null && r.statut != StatutRendu.aReprendre;

class _DevoirCard extends StatelessWidget {
  final DevoirModel devoir;
  final RenduModel? rendu;
  final String matiere;
  final DateTime maintenant;

  const _DevoirCard({
    required this.devoir,
    required this.rendu,
    required this.matiere,
    required this.maintenant,
  });

  @override
  Widget build(BuildContext context) {
    final fait = estFait(rendu);
    final aReprendre = rendu?.statut == StatutRendu.aReprendre;
    final enRetard = !fait && devoir.deadline.isBefore(maintenant);
    final urgent = !fait && estUrgent(devoir, maintenant);
    final couleur = fait ? AppColors.success : couleurPour(devoir.matiereId);
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      bordure: urgent ? AppColors.danger.withAlpha(100) : null,
      onTap: () => context.ouvrir('/etudiant/devoirs/${devoir.id}/rendu'),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: couleur.withAlpha(context.isDark ? 50 : 28),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
                fait ? Icons.check_circle_rounded : Icons.assignment_rounded,
                color: couleur,
                size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(devoir.titre,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: context.textPrimaryColor)),
                if (matiere.isNotEmpty)
                  Text(matiere,
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondaryColor)),
                const SizedBox(height: 4),
                Text(
                    t('Échéance : {deadline}',
                        {'deadline': dateHeure(devoir.deadline)}),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight:
                            urgent ? FontWeight.w600 : FontWeight.normal,
                        color: urgent
                            ? context.encre(AppColors.danger)
                            : context.textHintColor)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (rendu?.statut == StatutRendu.corrige)
            PastilleNote(rendu!.note)
          else if (aReprendre)
            Etiquette(t('À reprendre'), couleur: AppColors.indigo)
          else if (fait)
            EtiquetteDepot(rendu!, devoir.deadline)
          else if (urgent)
            Etiquette(enRetard ? t('En retard') : t('Urgent'),
                couleur: AppColors.danger)
          else
            Icon(Icons.chevron_right_rounded, color: context.textHintColor),
        ],
      ),
    );
  }
}
