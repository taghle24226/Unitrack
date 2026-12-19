import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../models/resultat_model.dart';
import '../../../models/user_model.dart';

typedef Apercu = ({
  List<(UserModel, ResultatModel)> lignes,
  int incomplets,
  int matieres,
});

typedef CleApercu = ({Promo promo, String semestre});

/// Résultats calculés à partir des notes saisies, avant publication.
final apercuResultatsProvider =
    FutureProvider.autoDispose.family<Apercu, CleApercu>((ref, cle) async {
  final calcul = ref.watch(calculProvider);
  final repo = ref.watch(repositoryProvider);
  final (etudiants, toutes, config) = await (
    ref.watch(etudiantsPromoProvider(cle.promo).future),
    ref.watch(matieresPromoProvider(cle.promo).future),
    ref.watch(configCalculProvider.future),
  ).wait;
  final matieres = toutes.where((m) => m.semestre == cle.semestre).toList();
  if (matieres.isEmpty) {
    return (lignes: <(UserModel, ResultatModel)>[], incomplets: 0, matieres: 0);
  }
  final (notes, absences) =
      await repo.notesEtAbsences([for (final m in matieres) m.id]);
  final maintenant = DateTime.now();
  final parCle = {for (final n in notes) (n.etudiantId, n.matiereId): n};
  return (
    lignes: [
      for (final e in etudiants)
        (
          e,
          calcul.calculerResultat(
            etudiantId: e.uid,
            semestre: cle.semestre,
            anneeUniv: Semestre.anneeUniversitaire(maintenant),
            matieres: matieres,
            notes: notes,
            absences: absences,
            config: config,
            publieAt: maintenant,
          ),
        ),
    ],
    incomplets: etudiants
        .where((e) => matieres
            .any((m) => calcul.notesManquantes(parCle[(e.uid, m.id)], m)))
        .length,
    matieres: matieres.length,
  );
});

class PublierResultatsScreen extends ConsumerStatefulWidget {
  const PublierResultatsScreen({super.key});

  @override
  ConsumerState<PublierResultatsScreen> createState() =>
      _PublierResultatsScreenState();
}

class _PublierResultatsScreenState extends ConsumerState<PublierResultatsScreen>
    with SoumissionMixin {
  CleApercu _cle = (promo: Promo.toutes.first, semestre: 'S1');

  static Color _couleur(String statut) => switch (statut) {
        'Admis' => AppColors.success,
        'Rattrapage' => AppColors.amber,
        _ => AppColors.danger,
      };

  Future<void> _publier(Apercu apercu) async {
    final n = apercu.lignes.length;
    final accord = await confirmer(
      context,
      titre: 'Publier les résultats ?',
      message: '$n étudiant${n > 1 ? 's' : ''} de ${_cle.promo.label} '
          '${n > 1 ? 'verront leur' : 'verra son'} bulletin du '
          '${Semestre.label(_cle.semestre).toLowerCase()}.'
          '${apercu.incomplets > 0 ? '\n\nAttention : ${apercu.incomplets} dossier${apercu.incomplets > 1 ? 's sont incomplets' : ' est incomplet'}. Chaque note absente compte pour 0.' : ''}'
          '\n\nUne nouvelle publication remplace la précédente.',
      action: 'Publier',
      danger: apercu.incomplets > 0,
    );
    if (!accord || !mounted) return;
    await soumettre(
      () => ref
          .read(repositoryProvider)
          .publierResultats([for (final (_, r) in apercu.lignes) r]),
      succes: 'Résultats publiés',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.bgColor,
        appBar: barreApp('Publier les résultats',
            accueil: AppRoutes.dashboardScolarite),
        body: Column(
          children: [
            Padding(
              padding: margesPage(context).copyWith(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelecteurPromo(
                    promo: _cle.promo,
                    onChange: envoi
                        ? null
                        : (p) => setState(
                            () => _cle = (promo: p, semestre: _cle.semestre)),
                  ),
                  const SizedBox(height: 10),
                  ChoixPastilles<String>(
                    options: [
                      for (final s in Semestre.tous) (s, Semestre.label(s)),
                    ],
                    valeur: _cle.semestre,
                    onChange: envoi
                        ? null
                        : (s) => setState(
                            () => _cle = (promo: _cle.promo, semestre: s)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: VueAsync(
                valeur: ref.watch(apercuResultatsProvider(_cle)),
                reessayer: () => ref.invalidate(apercuResultatsProvider(_cle)),
                contenu: _apercu,
              ),
            ),
          ],
        ),
      );

  Widget _apercu(Apercu apercu) {
    if (apercu.matieres == 0) {
      return EtatVide(
        icone: Icons.book_rounded,
        titre: 'Aucune matière pour ce semestre',
        message: 'Créez d\'abord les modules et matières de cette promotion.',
        action: OutlinedButton(
          onPressed: () => context.ouvrir(AppRoutes.credits),
          child: const Text('Gérer les matières'),
        ),
      );
    }
    if (apercu.lignes.isEmpty) {
      return const EtatVide(
          icone: Icons.groups_rounded,
          titre: 'Aucun étudiant dans cette promotion');
    }
    int nombre(String statut) =>
        apercu.lignes.where((l) => l.$2.statut == statut).length;
    return ListView(
      padding: margesPage(context),
      children: [
        Row(children: [
          for (final (i, s)
              in const ['Admis', 'Rattrapage', 'Ajourné'].indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Compteur(label: s, valeur: '${nombre(s)}', couleur: _couleur(s)),
          ],
        ]),
        const SizedBox(height: 14),
        if (apercu.incomplets > 0)
          BandeauInfo(
            '${apercu.incomplets} dossier${apercu.incomplets > 1 ? 's' : ''} avec des '
            'notes manquantes. Une note absente compte pour 0.',
            icone: Icons.warning_amber_rounded,
            couleur: AppColors.amber,
          ),
        const SizedBox(height: 18),
        const TitreSection('Récapitulatif'),
        const SizedBox(height: 10),
        for (final (etudiant, r) in apercu.lignes)
          Carte(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Avatar(etudiant.nomComplet),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(etudiant.nomComplet,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: context.textPrimaryColor)),
                      Text('${r.mention} · ${r.credits} crédits',
                          style: TextStyle(
                              fontSize: 12, color: context.textSecondaryColor)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(r.moyenneGenerale.toStringAsFixed(2),
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: context.textPrimaryColor)),
                    const SizedBox(height: 3),
                    Etiquette(r.statut, couleur: _couleur(r.statut)),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        GradientButton(
          label: 'Publier les résultats',
          icone: Icons.publish_rounded,
          gradient: AppColors.successGradient,
          chargement: envoi,
          onPressed: () => _publier(apercu),
        ),
      ],
    );
  }
}
