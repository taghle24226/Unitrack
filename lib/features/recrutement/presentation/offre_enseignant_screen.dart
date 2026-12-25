import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'commun.dart';
import 'offre_widgets.dart';

/// Offre vue par un enseignant : son état actuel, ce qui correspond, et de quoi
/// répondre. Une offre fermée reste lisible mais n'accepte plus de réponse.
class OffreEnseignantScreen extends ConsumerWidget {
  final String id;
  const OffreEnseignantScreen({super.key, required this.id});

  Future<void> _repondre(
      BuildContext context, WidgetRef ref, Fiche o, String genre) async {
    final cle = nouvelleCle();
    final question = genre == 'question';
    final r = await ouvrirFormulaire(
      context,
      titre: question ? t('Poser une question') : t('Proposer ma candidature'),
      message: question
          ? t('L\'établissement répondra dans une discussion privée.')
          : t('Votre message ouvre une discussion privée. Vous pourrez y joindre le CV de votre choix et proposer un autre horaire.'),
      champs: (_) => [
        ChampTexte('message', t('Message'),
            lignes: 4,
            max: 2000,
            initiale: question
                ? ''
                : t('Bonjour, je suis disponible pour enseigner {matiere}.',
                    {'matiere': o.texte('matiere')})),
      ],
      bouton: question ? t('Envoyer la question') : t('Envoyer ma candidature'),
      action: 'reseau.repondre',
      donnees: (v) => {
        'offreId': id,
        'message': v['message'],
        'genre': genre,
        'cle': cle,
      },
    );
    ref.invalidate(detailOffreProvider(id));
    final fil = '${r?['filId'] ?? ''}';
    if (fil.isNotEmpty && context.mounted) {
      context.ouvrir('${AppRoutes.opportunites}/fils/$fil');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(detailOffreProvider(id));
    Future<void> marquer(String marque, String succes) async {
      await agir(
          context, ref, 'reseau.marquer', {'id': id, 'marque': marque}, succes);
      ref.invalidate(detailOffreProvider(id));
    }

    return PageDetail(
      titre: valeur.valueOrNull?.texte('offre.matiere') ?? t('Offre'),
      accueil: AppRoutes.opportunites,
      valeur: valeur,
      reessayer: () => ref.invalidate(detailOffreProvider(id)),
      absent: t('Cette offre n\'existe plus.'),
      contenu: (d) {
        final o = d.sous('offre'), c = d.sous('correspondance');
        final ouverte = o.texte('statut') == 'publiee';
        final fil = d.texte('filId'), marque = d.texte('marque');
        return [
          if (!ouverte)
            BandeauInfo(
                switch (o.texte('statut')) {
                  'pourvue' => t('Cette offre est pourvue.'),
                  'annulee' => t('L\'établissement a annulé cette offre.'),
                  _ => t('Le délai de réponse est dépassé.'),
                },
                icone: Icons.event_busy_rounded),
          if (c.oui('connue') || c.textes('disciplines').isNotEmpty)
            CarteCorrespondance(c,
                titre: t('Ce qui vous correspond'), fuseau: c.texte('fuseau')),
          if (!c.oui('connue') && ouverte)
            BandeauInfo(t(
                'Vous n\'avez pas indiqué de disponibilité : l\'offre vous est montrée quand même, et vous pouvez proposer un autre horaire.')),
          ...detailOffre(o),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (fil.isNotEmpty)
              FilledButton.icon(
                  onPressed: () =>
                      context.ouvrir('${AppRoutes.opportunites}/fils/$fil'),
                  icon: const Icon(Icons.forum_rounded),
                  label: Text(t('Ouvrir la discussion')))
            else if (ouverte) ...[
              FilledButton.icon(
                  onPressed: () => _repondre(context, ref, o, 'candidature'),
                  icon: const Icon(Icons.send_rounded),
                  label: Text(t('Proposer ma candidature'))),
              OutlinedButton.icon(
                  onPressed: () => _repondre(context, ref, o, 'question'),
                  icon: const Icon(Icons.help_outline_rounded),
                  label: Text(t('Poser une question'))),
            ],
            if (marque == 'sauvegardee')
              BoutonAction(t('Ne plus sauvegarder'),
                  () => marquer('', t('Offre retirée de vos sauvegardes')),
                  icone: Icons.bookmark_remove_rounded)
            else if (ouverte)
              BoutonAction(t('Sauvegarder'),
                  () => marquer('sauvegardee', t('Offre sauvegardée')),
                  icone: Icons.bookmark_add_outlined),
            if (marque == 'refusee')
              BoutonAction(t('Remettre dans la liste'),
                  () => marquer('', t('Offre remise dans la liste')))
            else if (ouverte && fil.isEmpty)
              BoutonAction(t('Pas pour moi'),
                  () => marquer('refusee', t('Offre écartée')),
                  icone: Icons.visibility_off_outlined),
          ]),
        ];
      },
    );
  }
}
