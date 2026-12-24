import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/nombres.dart';
import '../../core/widgets/fichiers.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../models/parse.dart';

/// Versions remplacées d'un travail, la plus récente d'abord. Elles ne peuvent
/// plus être modifiées par personne.
class HistoriqueRendu extends ConsumerWidget {
  final String renduId;
  const HistoriqueRendu(this.renduId, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final versions =
        ref.watch(versionsRenduProvider(renduId)).valueOrNull ?? const [];
    if (versions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Carte(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            title: Text(
                tn(versions.length, '{n} version précédente',
                    '{n} versions précédentes'),
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimaryColor)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [for (final v in versions) _Version(v)],
          ),
        ),
      ),
    );
  }
}

class _Version extends StatelessWidget {
  final Fiche v;
  const _Version(this.v);

  @override
  Widget build(BuildContext context) {
    final note = lireDouble(v.champ('note'));
    final gris = TextStyle(fontSize: 13, color: context.textSecondaryColor);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
              [
                if (v.date('rendusAt') case final d?) dateHeure(d),
                if (note != null) '${nombre(note)}/20',
              ].join(' · '),
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: context.textPrimaryColor)),
          if (v.texte('texte').isNotEmpty) ...[
            const SizedBox(height: 4),
            TexteLibre(v.texte('texte'), style: gris),
          ],
          if (v.texte('feedback').isNotEmpty) ...[
            const SizedBox(height: 4),
            TexteLibre(
                t('Commentaire : {texte}', {'texte': v.texte('feedback')}),
                style: gris),
          ],
          if (v.texte('fichier').isNotEmpty) ...[
            const SizedBox(height: 8),
            LienFichier(v.texte('fichier')),
          ],
        ],
      ),
    );
  }
}
