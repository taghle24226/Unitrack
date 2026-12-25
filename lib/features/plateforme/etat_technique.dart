import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../services/auth_service.dart';
import 'console_commun.dart';

final _techniqueProvider = FutureProvider.autoDispose<Fiche>((ref) async =>
    Fiche.reponse(
        await ref.watch(backendProvider).appeler('plateforme.technique')));

/// Santé des envois différés : des nombres et des codes, aucun contenu.
class EtatTechnique extends ConsumerWidget {
  const EtatTechnique({super.key});

  Future<void> _relancer(BuildContext context, WidgetRef ref, String id) async {
    try {
      await appelerServeur(context, ref, 'plateforme.relancer', {'id': id});
      if (context.mounted) {
        afficherMessage(context, t('Événement remis en file.'));
      }
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
    ref.invalidate(_techniqueProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(_techniqueProvider);
    final f = valeur.valueOrNull;
    final echecs = f?.fiches('liste') ?? const <Fiche>[];
    return CarteListe(
      titre: t('État technique'),
      vide: '',
      lignes: [
        if (valeur.hasError) BandeauErreur(messageErreur(valeur.error!)),
        if (f != null) ...[
          CarteInfos(lignes: [
            (t('Événements en attente'), '${f.entier('enAttente')}'),
            (t('Échecs définitifs'), '${f.entier('echecs')}'),
            (
              t('Retard le plus long'),
              t('{n} min', {'n': f.entier('retardMinutes')})
            ),
          ]),
          if (echecs.isEmpty)
            Text(t('Aucun échec. Les envois différés suivent leur cours.')),
          for (final e in echecs)
            LigneDonnee(
              icone: Icons.sync_problem_rounded,
              titre: e.texte('type'),
              detail: '${momentTexte(e.date('le'))} · ${e.texte('code')}',
              action: TextButton(
                  onPressed: () => _relancer(context, ref, e.id),
                  child: Text(t('Relancer'))),
            ),
        ] else if (!valeur.hasError)
          Text(t('Chargement')),
      ],
    );
  }
}
