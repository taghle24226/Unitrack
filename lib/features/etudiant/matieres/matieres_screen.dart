import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/matiere_model.dart';

class MatieresScreen extends ConsumerWidget {
  const MatieresScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Mes matières'),
          accueil: AppRoutes.dashboardEtudiant, verre: true),
      body: VueAsync(
        valeur: ref.watch(mesMatieresProvider),
        reessayer: () => ref.invalidate(mesMatieresProvider),
        contenu: (matieres) => matieres.isEmpty
            ? EtatVide(
                icone: Icons.book_rounded,
                titre: t('Aucune matière'),
                message: t(
                    'Les matières de votre promotion apparaîtront ici dès que la scolarité les aura créées.'),
              )
            : ListView(
                padding: margesPage(context, sousBarre: true),
                children: [
                  _Resume(matieres),
                  const SizedBox(height: 16),
                  for (final m in matieres) _MatiereCard(m),
                ],
              ),
      ),
    );
  }
}

class _Resume extends StatelessWidget {
  final List<MatiereModel> matieres;
  const _Resume(this.matieres);

  @override
  Widget build(BuildContext context) {
    final n = matieres.length;
    return BandeauPage(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('Année en cours'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16)),
                Text(tn(n, '{n} matière', '{n} matières'),
                    style: const TextStyle(color: Colors.white, fontSize: 13)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(35),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              t('{credits} crédits',
                  {'credits': matieres.fold<int>(0, (s, m) => s + m.credits)}),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatiereCard extends StatelessWidget {
  final MatiereModel matiere;
  const _MatiereCard(this.matiere);

  @override
  Widget build(BuildContext context) {
    final couleur = couleurPour(matiere.id);
    return Carte(
      margin: const EdgeInsets.only(bottom: 10),
      bordure: couleur.withAlpha(60),
      onTap: () => context.ouvrir('/etudiant/matieres/${matiere.id}'),
      child: Row(
        children: [
          IconeMatiere(matiere),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(matiere.nom,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: context.textPrimaryColor)),
                const SizedBox(height: 3),
                Text(
                    matiere.enseignantNom.isEmpty
                        ? t('Enseignant à définir')
                        : matiere.enseignantNom,
                    style: TextStyle(
                        fontSize: 12, color: context.textSecondaryColor)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Etiquette(t('{n} cr.', {'n': matiere.credits}), couleur: couleur),
          Icon(Icons.chevron_right_rounded,
              color: context.textHintColor, size: 20),
        ],
      ),
    );
  }
}
