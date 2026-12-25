import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'commun.dart';
import 'fil_actions.dart';

String titreCv(Fiche c) =>
    '${c.texte('nom')} · ${t('version {n}', {'n': c.entier('version')})}';

/// Bibliothèque privée des CV et de leurs partages. Un CV n'est jamais lu par
/// UniTrack, ni utilisé pour choisir qui peut enseigner.
class CvsScreen extends ConsumerWidget {
  const CvsScreen({super.key});

  Future<void> _ajouter(BuildContext context, WidgetRef ref) async {
    final cle = nouvelleCle();
    final max =
        ref.read(etatReseauProvider).valueOrNull?.entier('cvMaxMo') ?? 5;
    await ouvrirFormulaire(
      context,
      titre: t('Ajouter un CV'),
      champs: (_) => [
        ChampFichier('fichier', t('CV en PDF'),
            aide: t(
                '{n} Mo au plus, sans mot de passe. Personne ne le voit tant que vous ne l\'envoyez pas.',
                {'n': max})),
      ],
      bouton: t('Ajouter'),
      action: 'cv.deposer',
      donnees: (v) => {...?fichierTransmis(v['fichier']), 'cle': cle},
      succes: t('CV ajouté. Il est en cours de vérification.'),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cvs = ref.watch(listeReseauProvider(ListeReseau.mesCvs));
    final partages = ref
            .watch(listeReseauProvider(ListeReseau.mesPartages))
            .valueOrNull
            ?.elements ??
        const <Fiche>[];
    final reseau = ref.watch(etatReseauProvider).valueOrNull;
    return PageListe(
      titre: t('Mes CV'),
      accueil: AppRoutes.opportunites,
      body: VueAsync(
        valeur: cvs,
        reessayer: () =>
            ref.invalidate(listeReseauProvider(ListeReseau.mesCvs)),
        contenu: (l) {
          final tries = [
            ...l.elements
          ]..sort((a, b) => b.entier('version').compareTo(a.entier('version')));
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              if (reseau != null && reseau.texte('analyse').isEmpty) ...[
                BandeauInfo(
                    t('L\'analyse des fichiers n\'est pas encore branchée : un CV ajouté reste privé et ne peut être envoyé à personne.'),
                    icone: Icons.shield_outlined),
                const SizedBox(height: 14),
              ],
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: BoutonAction(
                    t('Ajouter un CV'), () => _ajouter(context, ref),
                    icone: Icons.upload_file_rounded, principal: true),
              ),
              const SizedBox(height: 14),
              if (tries.isEmpty)
                EtatVide(
                    icone: Icons.description_outlined,
                    titre: t('Aucun CV'),
                    message: t(
                        'Gardez ici plusieurs versions, et choisissez laquelle envoyer à chaque établissement.')),
              for (final c in tries) ...[
                _LigneCv(c),
                const SizedBox(height: 8),
              ],
              if (partages.isNotEmpty) ...[
                const SizedBox(height: 14),
                TitreSection(t('CV envoyés')),
                const SizedBox(height: 10),
                for (final p in partages) ...[
                  _LignePartage(p),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _LigneCv extends ConsumerWidget {
  final Fiche c;
  const _LigneCv(this.c);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (libelle, couleur) = switch (c.texte('statut')) {
      'sain' => (t('Vérifié'), AppColors.success),
      'rejete' => (t('Refusé par l\'analyse'), AppColors.danger),
      _ => (t('En cours de vérification'), AppColors.amber),
    };
    return LigneDonnee(
      icone: Icons.picture_as_pdf_rounded,
      titre: titreCv(c),
      detail: [
        t('{n} Ko', {'n': (c.entier('taille') / 1024).ceil()}),
        if (c.date('creeLe') case final d?)
          t('ajouté le {date}', {'date': jourInstant(d)}),
        if (c.date('expireLe') case final d?)
          t('effacé le {date}', {'date': jourInstant(d)}),
      ].join(' · '),
      etiquettes: [Etiquette(libelle, couleur: couleur)],
      action: PopupMenuButton<String>(
        tooltip: t('Actions'),
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (v) async {
          if (v == 'ouvrir') return ouvrirCv(context, ref, cvId: c.id);
          if (await confirmer(context,
                  titre: t('Supprimer ce CV ?'),
                  message: t(
                      'Les établissements qui l\'ont reçu ne pourront plus l\'ouvrir. Une copie déjà enregistrée chez eux n\'est pas effacée.'),
                  action: t('Supprimer'),
                  danger: true) &&
              context.mounted) {
            await agir(
                context, ref, 'cv.supprimer', {'id': c.id}, t('CV supprimé'));
          }
        },
        itemBuilder: (_) => [
          if (c.texte('statut') != 'rejete')
            PopupMenuItem(value: 'ouvrir', child: Text(t('Ouvrir'))),
          PopupMenuItem(value: 'supprimer', child: Text(t('Supprimer'))),
        ],
      ),
    );
  }
}

class _LignePartage extends ConsumerWidget {
  final Fiche p;
  const _LignePartage(this.p);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actif = p.texte('statut') == 'actif';
    return LigneDonnee(
      icone: Icons.forward_to_inbox_rounded,
      titre: p.texte('etablissement'),
      detail: [
        titreCv(p),
        tn(p.entier('ouvertures'), '{n} ouverture', '{n} ouvertures'),
      ].join(' · '),
      etiquettes: [
        Etiquette(actif ? t('Accès ouvert') : t('Accès retiré'),
            couleur: actif ? AppColors.success : AppColors.textHint),
      ],
      action: PopupMenuButton<String>(
        tooltip: t('Actions'),
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (v) => v == 'journal'
            ? ouvrirPanneau<void>(context, (_) => _JournalAcces(p))
            : agir(context, ref, 'cv.revoquer', {'id': p.id},
                t('Accès retiré. Les prochaines ouvertures seront refusées.')),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'journal', child: Text(t('Qui l\'a ouvert'))),
          if (actif)
            PopupMenuItem(value: 'retirer', child: Text(t('Retirer l\'accès'))),
        ],
      ),
    );
  }
}

class _JournalAcces extends ConsumerWidget {
  final Fiche p;
  const _JournalAcces(this.p);

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreSection(t('Ouvertures de ce CV')),
            const SizedBox(height: 10),
            VueAsync(
              valeur: ref.watch(accesPartageProvider(p.id)),
              reessayer: () => ref.invalidate(accesPartageProvider(p.id)),
              contenu: (l) => l.isEmpty
                  ? Text(t('Personne ne l\'a encore ouvert.'))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final a in l)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Text(
                                '${a.texte('nom')} · ${jourOu(a.date('le'))}'),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      );
}
