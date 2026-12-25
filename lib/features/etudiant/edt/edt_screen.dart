import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/agenda_widgets.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/seance.dart';
import '../../examens/examens.dart';

class EdtScreen extends ConsumerStatefulWidget {
  const EdtScreen({super.key});

  @override
  ConsumerState<EdtScreen> createState() => _EdtScreenState();
}

class _EdtScreenState extends ConsumerState<EdtScreen> {
  late int _jour = ref
      .read(calendrierProvider)
      .jourCourant(ref.read(maintenantLocalProvider)());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Emploi du temps'),
          accueil: AppRoutes.dashboardEtudiant,
          actions: const [BoutonExportCalendrier.etudiant()],
          verre: true),
      body: VueAsync(
        valeur: ref.watch(monEdtProvider),
        reessayer: () => ref.invalidate(monEdtProvider),
        contenu: (edt) {
          if (edt == null) {
            return ListView(
              padding: margesPage(context, sousBarre: true),
              children: [
                const ExamensAVenir(),
                EtatVide(
                  icone: Icons.calendar_month_rounded,
                  titre: t('Emploi du temps non publié'),
                  message: t(
                      'La scolarité n\'a pas encore publié celui de votre promotion.'),
                ),
              ],
            );
          }
          final semaine = SemaineType.aVenir(
              SemaineType.depuisCreneaux(edt.creneaux),
              ref.watch(maintenantLocalProvider)());
          final seances = semaine[_jour]!;
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              const ExamensAVenir(),
              SelecteurJours(
                jour: _jour,
                semaine: semaine,
                onChange: (j) => setState(() => _jour = j),
              ),
              const SizedBox(height: 16),
              TitreJour(jour: _jour, nombre: seances.length),
              const SizedBox(height: 12),
              if (seances.isEmpty)
                EtatVide(
                    icone: Icons.event_available_rounded,
                    titre: t('Pas de cours ce jour'))
              else
                for (final s in seances) CarteSeance(seance: s),
              if (edt.publieAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    t('Version {version}, publiée le {publieAt}', {
                      'version': edt.version,
                      'publieAt': jourInstant(edt.publieAt!)
                    }),
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 11, color: context.textHintColor),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
