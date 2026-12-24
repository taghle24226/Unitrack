import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/nombres.dart';
import '../../core/widgets/depot_widgets.dart';
import '../../core/widgets/fichiers.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/note_widgets.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/verre.dart';
import '../../models/cours_model.dart';
import '../../models/devoir_model.dart';
import '../../models/rendu_model.dart';
import '../../services/unitrack_repository.dart';
import '../auth/providers/session_provider.dart';
import '../etudiant/matieres/matiere_detail_screen.dart' show DetailCours;
import 'classe_screen.dart';

/// Supports, devoirs et QCM de la classe, rangés par chapitre.
class TravauxClasse extends ConsumerWidget {
  final ContexteClasse c;
  const TravauxClasse(this.c, {super.key});

  void _creer(BuildContext context) => ouvrirPanneau<void>(
        context,
        (panneau) {
          Widget choix(
                  IconData icone, String titre, String detail, String route) =>
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LigneDonnee(
                  icone: icone,
                  titre: titre,
                  detail: detail,
                  onTap: () {
                    Navigator.pop(panneau);
                    context.ouvrir(route);
                  },
                ),
              );
          return Padding(
            padding: EdgeInsets.fromLTRB(
                20, 0, 20, 12 + MediaQuery.paddingOf(panneau).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TitreSection(t('Ajouter à la classe')),
                const SizedBox(height: 12),
                choix(
                    Icons.menu_book_rounded,
                    t('Support de cours'),
                    t('Texte, document et liens'),
                    '${AppRoutes.creerCours}?classe=${c.id}'),
                choix(
                    Icons.assignment_rounded,
                    t('Devoir'),
                    t('Consigne, échéance et grille de correction'),
                    '${AppRoutes.creerDevoir}?classe=${c.id}'),
                choix(
                    Icons.quiz_rounded,
                    t('QCM'),
                    t('Corrigé automatiquement, une seule tentative'),
                    '${c.route}/qcm'),
              ],
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cours = ref.watch(coursClasseProvider(c.id));
    final devoirs = ref.watch(devoirsClasseProvider(c.id));
    final rendus = c.etudiant
        ? ref.watch(mesRendusProvider)
        : const AsyncData(<RenduModel>[]);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: c.prof && !c.archivee
          ? FloatingActionButton.extended(
              onPressed: () => _creer(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(t('Ajouter')))
          : null,
      body: VueAsync(
        valeur: combiner(
            [cours, devoirs, rendus],
            () => (
                  cours.requireValue,
                  devoirs.requireValue,
                  {for (final r in rendus.requireValue) r.devoirId: r},
                )),
        reessayer: () {
          ref.invalidate(coursClasseProvider(c.id));
          ref.invalidate(devoirsClasseProvider(c.id));
        },
        contenu: (d) {
          final (supports, travaux, parDevoir) = d;
          if (supports.isEmpty && travaux.isEmpty) {
            return EtatVide(
                icone: Icons.assignment_rounded,
                titre: t('Rien de publié'),
                message: c.prof
                    ? t('Ajoutez un support, un devoir ou un QCM.')
                    : t('Les supports et devoirs de la classe apparaîtront ici.'));
          }
          // Sans chapitre d'abord, puis dans l'ordre alphabétique.
          final chapitres = {
            for (final x in supports) x.chapitre,
            for (final x in travaux) x.chapitre,
          }.toList()
            ..sort();
          final marges = margesPage(context, haut: 12);
          return ListView(
            padding: marges.copyWith(bottom: marges.bottom + 72),
            children: [
              for (final ch in chapitres) ...[
                if (ch.isNotEmpty || chapitres.length > 1) ...[
                  TitreSection(ch.isEmpty ? t('Sans chapitre') : ch),
                  const SizedBox(height: 10),
                ],
                for (final x in travaux)
                  if (x.chapitre == ch) ...[
                    _Devoir(c, x, parDevoir[x.id]),
                    const SizedBox(height: 8),
                  ],
                for (final x in supports)
                  if (x.chapitre == ch) ...[
                    _Support(c, x),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 14),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Devoir extends ConsumerWidget {
  final ContexteClasse c;
  final DevoirModel d;
  final RenduModel? rendu;
  const _Devoir(this.c, this.d, this.rendu);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passee = d.deadline.isBefore(ref.watch(horlogeProvider)());
    return LigneDonnee(
      icone: d.qcm ? Icons.quiz_rounded : Icons.assignment_rounded,
      titre: d.titre,
      detail: t('Échéance : {deadline}', {'deadline': dateHeure(d.deadline)}),
      etiquettes: [
        if (d.qcm) Etiquette(t('QCM'), couleur: AppColors.indigo),
      ],
      action: !c.etudiant
          ? null
          : switch (rendu?.statut) {
              StatutRendu.corrige => PastilleNote(rendu!.note),
              StatutRendu.aReprendre =>
                Etiquette(t('À reprendre'), couleur: AppColors.indigo),
              null => passee
                  ? Etiquette(t('En retard'), couleur: AppColors.danger)
                  : null,
              _ => EtiquetteDepot(rendu!, d.deadline),
            },
      onTap: () => c.etudiant
          ? context.ouvrir('/etudiant/devoirs/${d.id}/rendu')
          : ouvrirPanneau<void>(context, (_) => _DetailDevoir(d)),
    );
  }
}

/// Consigne relue par l'enseignant.
class _DetailDevoir extends StatelessWidget {
  final DevoirModel d;
  const _DetailDevoir(this.d);

  @override
  Widget build(BuildContext context) {
    final style =
        TextStyle(fontSize: 14, height: 1.5, color: context.textPrimaryColor);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(d.titre,
              style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 4),
          Text(t('Échéance : {deadline}', {'deadline': dateHeure(d.deadline)}),
              style:
                  TextStyle(fontSize: 12, color: context.textSecondaryColor)),
          if (d.consigne.isNotEmpty) ...[
            const SizedBox(height: 14),
            TexteLibre(d.consigne, style: style),
          ],
          if (d.fichierConsigne != null) ...[
            const SizedBox(height: 12),
            LienFichier(d.fichierConsigne!),
          ],
          if (d.criteres.isNotEmpty) ...[
            const SizedBox(height: 16),
            TitreSection(t('Grille de correction')),
            const SizedBox(height: 6),
            for (final x in d.criteres)
              Text('${x.nom} : ${nombre(x.sur)}', style: style),
          ],
          for (final (i, q) in d.questions.indexed) ...[
            const SizedBox(height: 14),
            TexteLibre('${i + 1}. ${q.enonce}',
                style: style.copyWith(fontWeight: FontWeight.w700)),
            for (final x in q.choix) TexteLibre('• $x', style: style),
          ],
        ],
      ),
    );
  }
}

class _Support extends ConsumerStatefulWidget {
  final ContexteClasse c;
  final CoursModel cours;
  const _Support(this.c, this.cours);

  @override
  ConsumerState<_Support> createState() => _SupportState();
}

class _SupportState extends ConsumerState<_Support> with SoumissionMixin {
  @override
  Widget build(BuildContext context) {
    final x = widget.cours;
    return LigneDonnee(
      icone: Icons.menu_book_rounded,
      titre: x.titre,
      detail: [
        dateCourte(x.createdAt),
        if (x.fichiers.isNotEmpty)
          tn(x.fichiers.length, '{n} fichier', '{n} fichiers'),
        if (x.liens.isNotEmpty) tn(x.liens.length, '{n} lien', '{n} liens'),
      ].join(' · '),
      action: x.statut == StatutCours.brouillon
          ? TextButton(
              onPressed: envoi
                  ? null
                  : () => soumettre(
                      () => ref.read(repositoryProvider).publierCours(x.id),
                      succes: t('Cours publié')),
              child: Text(t('Publier')))
          : widget.c.etudiant
              ? BoutonFavori(x.id)
              : null,
      onTap: () => ouvrirPanneau<void>(context, (_) => DetailCours(x)),
    );
  }
}

/// Garde un support dans les favoris personnels de l'étudiant.
class BoutonFavori extends ConsumerWidget {
  final String coursId;
  const BoutonFavori(this.coursId, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favori =
        ref.watch(favorisProvider).valueOrNull?.contains(coursId) ?? false;
    return IconButton(
      tooltip: favori ? t('Retirer des favoris') : t('Ajouter aux favoris'),
      isSelected: favori,
      onPressed: () {
        final uid = ref.read(currentUserProvider).valueOrNull?.uid;
        if (uid == null) return;
        ecrire(ref
                .read(repositoryProvider)
                .definirFavori(uid, coursId, !favori))
            .ignore();
      },
      icon: Icon(favori ? Icons.star_rounded : Icons.star_border_rounded,
          color: favori ? context.encre(AppColors.amber) : null),
    );
  }
}
