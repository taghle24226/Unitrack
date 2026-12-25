import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import 'commun.dart';

/// Confie un échange ou une offre à des recruteurs habilités. On ne peut pas
/// s'ouvrir soi-même une conversation : le serveur le refuse aussi.
Future<void> affecterRecruteurs(BuildContext context, WidgetRef ref,
    {String? filId, String? offreId, List<String> actuels = const []}) async {
  final r = await agir(context, ref, 'recrutement.recruteurs', const {});
  if (r == null || !context.mounted) return;
  final agents = Fiche.liste(r['recruteurs']);
  if (agents.isEmpty) {
    afficherMessage(context,
        t('Personne n\'est habilité à recruter. Donnez le rôle Recruteur dans « Équipe et accès ».'),
        erreur: true);
    return;
  }
  await ouvrirFormulaire(
    context,
    titre: t('Qui suit cet échange ?'),
    message: t(
        'Seules ces personnes lisent la discussion. L\'enseignant voit qu\'une autre personne la suit.'),
    champs: (_) => [
      ChampPlusieurs('recruteurs', t('Recruteurs'), initiale: [
        for (final a in agents)
          if (actuels.contains(a.texte('uid'))) a.texte('uid'),
      ], options: [
        for (final a in agents) (a.texte('uid'), a.texte('nom'))
      ]),
    ],
    bouton: t('Enregistrer'),
    action: 'recrutement.affecter',
    donnees: (v) => {
      if (filId != null) 'filId': filId,
      if (offreId != null) 'offreId': offreId,
      'recruteurs': [...v['recruteurs']! as Iterable],
    },
    succes: t('Recruteurs enregistrés'),
  );
}
