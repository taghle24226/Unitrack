import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: barreApp('Mes notes', accueil: AppRoutes.dashboardEtudiant),
      body: VueAsync(
        valeur: ref.watch(releveProvider),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (lignes) {
          if (lignes.isEmpty) {
            return const EtatVide(
              icone: Icons.grade_rounded,
              titre: 'Aucune note',
              message:
                  'Les matières de votre promotion ne sont pas encore créées.',
            );
          }
          final moyenne = ref.watch(calculProvider).moyenneGenerale(
              lignes.map((l) => (l.moyenne, l.matiere.coefficient)));
          return ListView(
            padding: margesPage(context),
            children: [
              BandeauPage(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Moyenne générale provisoire',
                              style:
                                  TextStyle(color: Colors.white, fontSize: 13)),
                          const SizedBox(height: 4),
                          Text(
                            moyenne == null
                                ? 'Pas encore de note'
                                : '${moyenne.toStringAsFixed(2)} / 20',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: moyenne == null ? 18 : 28,
                                letterSpacing: -0.5),
                          ),
                        ],
                      ),
                    ),
                    if (moyenne != null)
                      Icon(
                          moyenne >= 10
                              ? Icons.check_circle_rounded
                              : Icons.warning_rounded,
                          color: Colors.white,
                          size: 34),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (final l in lignes)
                Carte(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  onTap: () =>
                      context.ouvrir('/etudiant/matieres/${l.matiere.id}'),
                  child: Row(
                    children: [
                      IconeMatiere(l.matiere),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.matiere.nom,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: context.textPrimaryColor)),
                            Text('Coeff. ${l.matiere.coefficient}',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: context.textSecondaryColor)),
                          ],
                        ),
                      ),
                      PastilleNote(l.moyenne),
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
