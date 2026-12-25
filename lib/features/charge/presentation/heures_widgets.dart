import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../application/charge_providers.dart';
import '../domain/bilan_heures.dart';
import '../domain/charge_enseignants.dart';

/// Mois affiché, avec le précédent et le suivant.
class SelecteurMois extends ConsumerWidget {
  const SelecteurMois({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(moisHeuresProvider);
    void aller(int n) => ref.read(moisHeuresProvider.notifier).state =
        DateTime(m.year, m.month + n);
    return Row(children: [
      IconButton(
          tooltip: t('Mois précédent'),
          onPressed: () => aller(-1),
          icon: const Icon(Icons.chevron_left_rounded)),
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(moisAnnee(m),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor)),
        ),
      ),
      IconButton(
          tooltip: t('Mois suivant'),
          onPressed: () => aller(1),
          icon: const Icon(Icons.chevron_right_rounded)),
    ]);
  }
}

/// Obligation telle que l'établissement l'a saisie, jamais devinée.
String contratTexte(BilanHeures b) => [
      switch (b.statut) {
        'permanent' => t('Permanent'),
        'vacataire' => t('Vacataire'),
        _ => '',
      },
      switch ((b.contrat, b.periodeContrat)) {
        (null, _) => t('obligation non renseignée'),
        (final h?, 'semaine') => t('{n} h par semaine', {'n': h}),
        (final h?, 'semestre') => t('{n} h par semestre', {'n': h}),
        (final h?, _) => t('{n} h par an', {'n': h}),
      },
    ].where((x) => x.isNotEmpty).join(' · ');

/// Une ligne par nature d'heures.
List<(String, String)> lignesBilan(BilanHeures b) => [
      (t('Planifiées'), dureeTexte(b.planifiees)),
      (t('Assurées'), dureeTexte(b.assurees)),
      (t('Annulées'), dureeTexte(b.annulees)),
      (t('Passées, non déclarées'), dureeTexte(b.nonDeclarees)),
      if (b.vacations > 0) (t('Vacations assurées'), dureeTexte(b.vacations)),
      if (b.surveillances > 0)
        (t('Surveillances d\'examen'), dureeTexte(b.surveillances)),
      (t('Contrat'), contratTexte(b)),
    ];
