import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/agenda_widgets.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/seance.dart';
import '../../examens/examens.dart';

class EdtEnseignantScreen extends ConsumerStatefulWidget {
  const EdtEnseignantScreen({super.key});

  @override
  ConsumerState<EdtEnseignantScreen> createState() =>
      _EdtEnseignantScreenState();
}

class _EdtEnseignantScreenState extends ConsumerState<EdtEnseignantScreen> {
  late int _jour = ref
      .read(calendrierProvider)
      .jourCourant(ref.read(maintenantLocalProvider)());

  @override
  Widget build(BuildContext context) {
    final matieres = ref.watch(matieresEnseignantProvider);
    final edts = ref.watch(tousLesEdtProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Mon planning'),
          accueil: AppRoutes.dashboardEnseignant,
          actions: const [BoutonExportCalendrier.enseignant()],
          verre: true),
      body: VueAsync(
        valeur: combiner(
          [matieres, edts],
          () => SemaineType.aVenir(
              SemaineType.pourMatieres(edts.requireValue,
                  {for (final m in matieres.requireValue) m.id}),
              ref.watch(maintenantLocalProvider)()),
        ),
        reessayer: () {
          ref.invalidate(matieresEnseignantProvider);
          ref.invalidate(tousLesEdtProvider);
        },
        contenu: (semaine) {
          final seances = semaine[_jour]!;
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              ExamensAVenir(matieres: {
                for (final m in matieres.valueOrNull ?? const []) m.id as String
              }),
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
                    titre: t('Pas de séance ce jour')),
              for (final s in seances)
                CarteSeance(
                  seance: s,
                  action: PopupMenuButton<String>(
                    tooltip: t('Actions'),
                    icon: Icon(Icons.more_vert_rounded,
                        color: context.textSecondaryColor),
                    onSelected: (route) => context.ouvrir(route),
                    itemBuilder: (_) => [
                      if (s.estTdOuTp)
                        PopupMenuItem(
                          value: '/enseignant/absences/${s.matiereId}',
                          child: Text(t('Saisir les absences')),
                        ),
                      PopupMenuItem(
                        value: '/enseignant/notes/${s.matiereId}',
                        child: Text(t('Saisir les notes')),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
