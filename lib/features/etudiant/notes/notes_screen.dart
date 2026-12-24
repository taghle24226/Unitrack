import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/periode_widgets.dart';
import '../../../core/widgets/ui.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periode = ref.watch(periodeProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Mes notes'),
          accueil: AppRoutes.dashboardEtudiant, verre: true),
      body: VueAsync(
        valeur: ref.watch(releveProvider(periode)),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (releve) {
          if (releve.lignes.isEmpty) {
            return EtatVide(
              icone: Icons.grade_rounded,
              titre: t('Aucune note'),
              message: t(
                  'Les matières de votre promotion ne sont pas encore créées.'),
            );
          }
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              const SelecteurPeriode(),
              _Moyenne(releve),
              const SizedBox(height: 16),
              for (final l in releve.lignes) _Ligne(l, releve),
              const SizedBox(height: 6),
              Text(
                t('La couleur indique le niveau de la note. Seul le bulletin '
                    'publié par la scolarité donne la décision officielle.'),
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Moyenne extends ConsumerWidget {
  final Releve releve;
  const _Moyenne(this.releve);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moyenne = releve.moyenne;
    final seuil = releve.config.seuilSemestre;
    // Le seuil s'applique à un semestre : aucune décision pour l'année.
    final atteint = moyenne == null || releve.periode == periodeAnnee
        ? null
        : ref.watch(calculProvider).estSemestreValide(moyenne, releve.config);
    return BandeauPage(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    t('Moyenne provisoire · {periode}',
                        {'periode': nomPeriode(releve.periode)}),
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
                const SizedBox(height: 4),
                Text(
                  moyenne == null
                      ? t('Pas encore de note')
                      : '${moyenneTexte(moyenne, seuil: seuil)} / 20',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: moyenne == null ? 18 : 28,
                      fontFeatures: chiffresAlignes,
                      letterSpacing: -0.5),
                ),
                if (atteint != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    atteint
                        ? t('Au-dessus du seuil du semestre ({seuil})',
                            {'seuil': nombre(seuil)})
                        : t('Sous le seuil du semestre ({seuil})',
                            {'seuil': nombre(seuil)}),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          if (atteint != null)
            Icon(atteint ? Icons.check_circle_rounded : Icons.flag_rounded,
                color: Colors.white, size: 32),
        ],
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  final LigneNote ligne;
  final Releve releve;
  const _Ligne(this.ligne, this.releve);

  @override
  Widget build(BuildContext context) {
    final m = ligne.matiere;
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: () => context.ouvrir('/etudiant/matieres/${m.id}'),
      child: Row(
        children: [
          IconeMatiere(m),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.nom,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: context.textPrimaryColor)),
                Text(
                    [
                      t('Coeff. {n}', {'n': m.coefficient}),
                      if (releve.periode == periodeAnnee) m.semestre,
                    ].join(' · '),
                    style: TextStyle(
                        fontSize: 12, color: context.textSecondaryColor)),
                if (ligne.aConfirmer)
                  Text(
                      t('Une ancienne note sans année n\'est pas comptée : '
                          'l\'enseignant doit la confirmer.'),
                      style: TextStyle(
                          fontSize: 12, color: context.encre(AppColors.amber))),
              ],
            ),
          ),
          PastilleNote(ligne.moyenne),
        ],
      ),
    );
  }
}
