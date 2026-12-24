import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/nombres.dart';
import '../../core/widgets/depot_widgets.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/note_widgets.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../models/devoir_model.dart';
import '../../models/fiche.dart';
import '../../models/rendu_model.dart';
import '../../services/auth_service.dart';
import 'classe_screen.dart';

/// Notes de devoir de la classe. Elles restent distinctes de la moyenne
/// provisoire et du résultat officiel : seul un report explicite les fait
/// entrer dans le carnet.
class NotesClasse extends ConsumerWidget {
  final ContexteClasse c;
  const NotesClasse(this.c, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      c.etudiant ? _MesNotes(c) : _Grille(c);
}

class _MesNotes extends ConsumerWidget {
  final ContexteClasse c;
  const _MesNotes(this.c);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devoirs = ref.watch(devoirsClasseProvider(c.id));
    final rendus = ref.watch(mesRendusProvider);
    return VueAsync(
      valeur: combiner(
          [devoirs, rendus], () => (devoirs.requireValue, rendus.requireValue)),
      reessayer: () => ref.invalidate(devoirsClasseProvider(c.id)),
      contenu: (d) {
        final (liste, mesRendus) = d;
        final parDevoir = {for (final r in mesRendus) r.devoirId: r};
        if (liste.isEmpty) {
          return EtatVide(
              icone: Icons.grade_rounded, titre: t('Aucun devoir noté'));
        }
        return ListView(
          padding: margesPage(context, haut: 12),
          children: [
            BandeauInfo(t(
                'Ce sont les notes de vos devoirs. La moyenne et le résultat officiel sont dans « Mes notes » et « Bulletin ».')),
            const SizedBox(height: 12),
            for (final x in liste) ...[
              LigneDonnee(
                icone: x.qcm ? Icons.quiz_rounded : Icons.assignment_rounded,
                titre: x.titre,
                detail: t('Échéance : {deadline}',
                    {'deadline': dateHeure(x.deadline)}),
                action: _EtatRendu(x, parDevoir[x.id]),
                onTap: () => context.ouvrir('/etudiant/devoirs/${x.id}/rendu'),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

/// Où en est un travail : note, dépôt, retour ou manque.
class _EtatRendu extends ConsumerWidget {
  final DevoirModel d;
  final RenduModel? r;
  const _EtatRendu(this.d, this.r);

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (r?.statut) {
        StatutRendu.corrige => PastilleNote(r!.note),
        StatutRendu.aReprendre =>
          Etiquette(t('Retourné'), couleur: AppColors.indigo),
        null => d.deadline.isBefore(ref.watch(horlogeProvider)())
            ? Etiquette(t('Manquant'), couleur: AppColors.danger)
            : Etiquette(t('Pas encore rendu'), couleur: AppColors.textHint),
        _ => EtiquetteDepot(r!, d.deadline, sinon: t('À corriger')),
      };
}

/// Un devoir à la fois : tous les étudiants de la classe, y compris ceux qui
/// n'ont rien rendu.
class _Grille extends ConsumerStatefulWidget {
  final ContexteClasse c;
  const _Grille(this.c);

  @override
  ConsumerState<_Grille> createState() => _GrilleState();
}

class _GrilleState extends ConsumerState<_Grille> {
  String? _devoirId;

  Future<void> _reporter(
      List<DevoirModel> devoirs, Map<String, String> noms) async {
    Map<String, Object?> donnees(Valeurs v, bool simulation) => {
          'matiereId': widget.c.classe.texte('matiereId'),
          'champ': v['champ'],
          'devoirs': [...v['devoirs']! as Set<String>],
          'simulation': simulation,
        };
    Map<String, Object?>? demande;
    final essai = await ouvrirFormulaire(
      context,
      titre: t('Reporter dans le carnet de notes'),
      message: t(
          'La note reportée est la moyenne des devoirs choisis. Rien n\'est écrit à cette étape.'),
      champs: (_) => [
        ChampPlusieurs('devoirs', t('Devoirs'),
            options: [for (final d in devoirs) (d.id, d.titre)]),
        ChampChoix('champ', t('Colonne du carnet'), options: [
          ('td', t('TD')),
          ('tp', t('TP')),
          ('examen', t('Examen')),
        ]),
      ],
      bouton: t('Prévisualiser'),
      action: 'carnet.reporter',
      donnees: (v) {
        demande = donnees(v, false);
        return donnees(v, true);
      },
    );
    if (essai == null || demande == null || !mounted) return;
    final r = Fiche.reponse(essai);
    final incomplets = [for (final u in r.textes('incomplets')) noms[u] ?? u];
    if (r.entier('reportes') == 0) {
      afficherMessage(
          context, t('Aucun étudiant n\'a encore une note à tous ces devoirs.'),
          erreur: true);
      return;
    }
    if (!await confirmer(
      context,
      titre: t('Confirmer le report ?'),
      message: [
        tn(r.entier('reportes'), '{n} note sera écrite.',
            '{n} notes seront écrites.'),
        t('Une note déjà présente dans cette colonne est remplacée, jamais additionnée.'),
        if (incomplets.isNotEmpty)
          t('Sans note complète, non reportés : {noms}',
              {'noms': incomplets.join(', ')}),
      ].join('\n\n'),
      action: t('Reporter'),
    )) {
      return;
    }
    if (!mounted) return;
    try {
      await appelerServeur(context, ref, 'carnet.reporter', demande!);
      if (mounted) afficherMessage(context, t('Notes reportées'));
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final devoirs = ref.watch(devoirsClasseProvider(c.id));
    final rendus = ref.watch(rendusEnseignantProvider);
    final participants = ref.watch(participantsProvider(c.id));
    final titulaire =
        (ref.watch(matieresEnseignantProvider).valueOrNull ?? const [])
            .any((m) => m.id == c.classe.texte('matiereId'));
    return VueAsync(
      valeur: combiner(
          [devoirs, rendus, participants],
          () => (
                // Chaque enseignant corrige ses propres devoirs.
                [
                  for (final d in devoirs.requireValue)
                    if (d.enseignantId == c.user.uid) d,
                ],
                rendus.requireValue,
                [
                  for (final p in participants.requireValue)
                    if (p.texte('statut') == 'actif') p,
                ],
              )),
      reessayer: () {
        ref.invalidate(devoirsClasseProvider(c.id));
        ref.invalidate(participantsProvider(c.id));
      },
      contenu: (d) {
        final (liste, tous, eleves) = d;
        if (liste.isEmpty) {
          return EtatVide(
              icone: Icons.grade_rounded,
              titre: t('Aucun devoir noté'),
              message:
                  t('Créez un devoir dans « Travaux » pour le corriger ici.'));
        }
        final devoir =
            liste.where((x) => x.id == _devoirId).firstOrNull ?? liste.last;
        final parEtudiant = {
          for (final r in tous)
            if (r.devoirId == devoir.id) r.etudiantId: r,
        };
        final maintenant = ref.watch(horlogeProvider)();
        String etat(Fiche p) => switch (parEtudiant[p.id]?.statut) {
              StatutRendu.corrige => 'corrige',
              StatutRendu.aReprendre => 'retourne',
              null =>
                devoir.deadline.isBefore(maintenant) ? 'manquant' : 'attendu',
              _ => 'aCorriger',
            };
        final manquants = eleves.where((p) => etat(p) == 'manquant').length;
        return ListeDonnees<Fiche>(
          key: ValueKey(devoir.id),
          cle: 'notes-classe',
          sousBarre: false,
          elements: eleves,
          texte: (p) => '${p.texte('nom')} ${p.texte('matricule')}',
          entete: [
            DropdownButtonFormField<String>(
              initialValue: devoir.id,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Devoir')),
              items: [
                for (final x in liste)
                  DropdownMenuItem(
                      value: x.id,
                      child: Text(x.titre, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _devoirId = v),
            ),
            const SizedBox(height: 10),
            Text(
                [
                  t('{n} rendus sur {total}',
                      {'n': parEtudiant.length, 'total': eleves.length}),
                  if (manquants > 0)
                    tn(manquants, '{n} manquant', '{n} manquants'),
                ].join(' · '),
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              // Le carnet de la matière appartient à son titulaire.
              if (titulaire && !c.archivee)
                FilledButton.tonalIcon(
                    onPressed: () => _reporter(
                        liste, {for (final p in eleves) p.id: p.texte('nom')}),
                    icon: const Icon(Icons.drive_file_move_rounded, size: 18),
                    label: Text(t('Reporter dans le carnet'))),
              BoutonExport(
                nom: 'notes',
                colonnes: [
                  t('Matricule'), t('Étudiant'), t('Groupe'), //
                  for (final x in liste) x.titre,
                ],
                lignes: () {
                  final notes = {
                    for (final r in tous)
                      if (r.statut == StatutRendu.corrige)
                        (r.etudiantId, r.devoirId): r.note,
                  };
                  return [
                    for (final p in eleves)
                      [
                        p.texte('matricule'), p.texte('nom'), //
                        p.texte('groupe'),
                        for (final x in liste)
                          switch (notes[(p.id, x.id)]) {
                            final n? => nombre(n),
                            _ => '',
                          },
                      ],
                  ];
                },
              ),
            ]),
            const SizedBox(height: 12),
          ],
          filtres: [
            Filtre(
                'etat',
                t('État'),
                [
                  ('aCorriger', t('À corriger')),
                  ('corrige', t('Corrigés')),
                  ('retourne', t('Retournés')),
                  ('manquant', t('Manquants')),
                ],
                (p, v) => etat(p) == v),
            if (c.classe.textes('groupes').isNotEmpty)
              Filtre(
                  'groupe',
                  t('Groupe'),
                  [for (final g in c.classe.textes('groupes')) (g, g)],
                  (p, v) => p.texte('groupe') == v),
          ],
          vide: EtatVide(
              icone: Icons.person_add_rounded, titre: t('Aucun étudiant')),
          ligne: (context, p) {
            final r = parEtudiant[p.id];
            return LigneDonnee(
              avatar: Avatar(p.texte('nom')),
              titre: p.texte('nom'),
              detail: [p.texte('matricule'), p.texte('groupe')]
                  .where((x) => x.isNotEmpty)
                  .join(' · '),
              action: _EtatRendu(devoir, r),
              // Un QCM est corrigé par le serveur : rien à reprendre à la main.
              onTap: r == null || devoir.qcm
                  ? null
                  : () => context.ouvrir('${AppRoutes.rendus}/${r.id}'),
            );
          },
        );
      },
    );
  }
}
