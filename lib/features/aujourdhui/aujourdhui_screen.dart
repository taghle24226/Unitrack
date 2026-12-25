import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/accueil_providers.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/agenda_widgets.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/depot_widgets.dart';
import '../../core/widgets/edt_widgets.dart';
import '../../core/widgets/ui.dart';
import '../../models/calendrier_model.dart';
import '../../models/devoir_model.dart';
import '../../models/rendu_model.dart';
import '../../models/seance.dart';
import '../../services/agenda.dart';
import '../examens/examens.dart';

/// Journée de l'étudiant : séances et échéances dans l'ordre.
class AujourdhuiScreen extends ConsumerStatefulWidget {
  const AujourdhuiScreen({super.key});

  @override
  ConsumerState<AujourdhuiScreen> createState() => _AujourdhuiScreenState();
}

class _AujourdhuiScreenState extends ConsumerState<AujourdhuiScreen> {
  int _decalage = 0;

  @override
  Widget build(BuildContext context) {
    final semaine = ref.watch(maSemaineProvider);
    final devoirs = ref.watch(mesDevoirsProvider);
    final rendus = ref.watch(mesRendusProvider);
    final maintenant =
        ref.watch(minuteProvider).valueOrNull ?? ref.read(horlogeProvider)();
    final calendrier = ref.watch(calendrierProvider);
    final jour = calendrier.jour(maintenant, _decalage);
    return PageListe(
      titre: switch (_decalage) {
        0 => t('Aujourd\'hui'),
        1 => t('Demain'),
        _ => dateLongue(jour),
      },
      accueil: AppRoutes.dashboardEtudiant,
      actions: const [BoutonExportCalendrier.etudiant()],
      body: VueAsync(
        valeur: combiner(
            [semaine, devoirs, rendus],
            () => (
                  semaine.requireValue,
                  devoirs.requireValue,
                  rendus.requireValue
                )),
        reessayer: () {
          ref.invalidate(monEdtProvider);
          ref.invalidate(mesDevoirsProvider);
          ref.invalidate(mesRendusProvider);
        },
        contenu: (d) =>
            _journee(d.$1, d.$2, d.$3, jour, maintenant, calendrier),
      ),
    );
  }

  Widget _journee(
      Semaine semaine,
      List<DevoirModel> devoirs,
      List<RenduModel> rendus,
      DateTime jour,
      DateTime maintenant,
      CalendrierUniversitaire calendrier) {
    final seances = Agenda.seances(semaine, jour, calendrier);
    final fermeture = calendrier.fermeture(jour);
    final echeances = Agenda.echeances(devoirs, jour, calendrier);
    final parDevoir = {for (final r in rendus) r.devoirId: r};
    EtatTravail etat(DevoirModel d) =>
        etatTravail(parDevoir[d.id], d.deadline, maintenant);
    final restants = Agenda.aRendre(devoirs, rendus, maintenant);
    return ListView(
      padding: margesPage(context, sousBarre: true),
      children: [
        Row(children: [
          IconButton(
            tooltip: t('Jour précédent'),
            onPressed:
                _decalage == 0 ? null : () => setState(() => _decalage--),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(dateLongue(jour),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimaryColor)),
          ),
          IconButton(
            tooltip: t('Jour suivant'),
            onPressed:
                _decalage == 6 ? null : () => setState(() => _decalage++),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
        const SizedBox(height: 16),
        if (fermeture != null) ...[
          BandeauInfo(
              fermeture.isEmpty
                  ? t('Pas de cours hebdomadaire ce jour-là.')
                  : fermeture,
              icone: Icons.event_busy_rounded),
          const SizedBox(height: 16),
        ],
        ExamensAVenir(jour: jour),
        TitreSection(t('Séances')),
        const SizedBox(height: 12),
        if (seances.isEmpty)
          Carte(
            child: Text(t('Aucune séance ce jour'),
                style: TextStyle(color: context.textSecondaryColor)),
          ),
        for (final s in seances)
          CarteSeance(
            seance: s.seance,
            enCours: s.enCours(maintenant),
            onTap: s.seance.matiereId.isEmpty
                ? null
                : () =>
                    context.ouvrir('/etudiant/matieres/${s.seance.matiereId}'),
          ),
        const SizedBox(height: 14),
        SectionAccueil<DevoirModel>(
          titre: t('Échéances du jour'),
          valeur: AsyncData(echeances),
          maximum: echeances.length,
          vide: t('Aucune échéance ce jour.'),
          ligne: (d) => LigneAccueil(
            icone: iconeTravail(etat(d)),
            couleur: couleurTravail(etat(d)),
            titre: d.titre,
            detail: switch (etat(d)) {
              EtatTravail.aFaire =>
                t('avant {heure}', {'heure': heure(d.deadline)}),
              EtatTravail.aReprendre =>
                t('À reprendre avant {heure}', {'heure': heure(d.deadline)}),
              final e => libelleTravail(e),
            },
            onTap: () => context.ouvrir('/etudiant/devoirs/${d.id}/rendu'),
          ),
        ),
        if (_decalage == 0) ...[
          const SizedBox(height: 24),
          SectionAccueil<DevoirModel>(
            titre: t('À préparer'),
            valeur: AsyncData([
              for (final d in restants)
                if (!echeances.contains(d)) d,
            ]),
            maximum: 5,
            vide: t('Rien d\'autre à rendre.'),
            ligne: (d) => LigneAccueil(
              icone: Icons.upcoming_rounded,
              couleur: d.deadline.isBefore(maintenant)
                  ? AppColors.danger
                  : AppColors.primary,
              titre: d.titre,
              detail: dansCombien(d.deadline, maintenant),
              onTap: () => context.ouvrir('/etudiant/devoirs/${d.id}/rendu'),
            ),
          ),
        ],
      ],
    );
  }
}
