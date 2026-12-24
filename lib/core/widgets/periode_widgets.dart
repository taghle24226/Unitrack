import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/promo.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import 'formulaire.dart';

/// Nom affiché d'une période : un semestre, ou l'année entière.
String nomPeriode(String periode) =>
    periode == periodeAnnee ? t('Année entière') : t(Semestre.label(periode));

/// Choix du semestre, commun aux notes, aux objectifs et au simulateur.
/// Absent s'il n'y a qu'un semestre.
class SelecteurPeriode extends ConsumerWidget {
  /// Propose aussi la vue de l'année entière.
  final bool annee;
  const SelecteurPeriode({super.key, this.annee = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final semestres = ref.watch(semestresProvider);
    if (semestres.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ChoixPastilles<String>(
        options: [
          for (final s in semestres) (s, nomPeriode(s)),
          if (annee) (periodeAnnee, nomPeriode(periodeAnnee)),
        ],
        valeur: ref.watch(periodeProvider),
        onChange: (p) => ref.read(periodeChoisieProvider.notifier).state = p,
      ),
    );
  }
}
