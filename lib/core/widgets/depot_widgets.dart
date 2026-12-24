import 'package:flutter/material.dart';

import '../../models/rendu_model.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../utils/dates.dart';
import 'ui.dart';

/// Résumé d'un dépôt : reçu, en retard ou en attente du réseau.
class EtiquetteDepot extends StatelessWidget {
  final RenduModel rendu;

  /// `null` si l'échéance n'est pas connue.
  final DateTime? echeance;

  /// Texte affiché quand il n'y a rien à signaler.
  final String sinon;

  const EtiquetteDepot(this.rendu, this.echeance,
      {super.key, this.sinon = 'Rendu'});

  @override
  Widget build(BuildContext context) =>
      switch (rendu.ponctualite(echeance ?? DateTime(9999))) {
        PonctualiteRendu.enAttente => Etiquette(t('Envoi en attente'),
            couleur: AppColors.amber, icone: Icons.cloud_upload_rounded),
        PonctualiteRendu.enRetard => Etiquette(t('Reçu en retard'),
            couleur: AppColors.danger, icone: Icons.schedule_rounded),
        _ => Etiquette(t(sinon),
            couleur: sinon == 'Rendu' ? AppColors.success : AppColors.amber),
      };
}

/// Détail des deux heures d'un dépôt. L'heure de l'appareil et celle du serveur
/// sont toujours distinguées.
class SuiviDepot extends StatelessWidget {
  final RenduModel rendu;
  final DateTime? echeance;
  const SuiviDepot(this.rendu, this.echeance, {super.key});

  @override
  Widget build(BuildContext context) {
    final limite = echeance ?? DateTime(9999);
    final (icone, couleur, texte) = switch (rendu.ponctualite(limite)) {
      PonctualiteRendu.enAttente => (
          Icons.cloud_upload_rounded,
          AppColors.amber,
          t('Enregistré sur cet appareil. Le serveur ne l\'a pas encore reçu : '
              'l\'envoi se fera au retour du réseau.')
        ),
      PonctualiteRendu.aLHeure => (
          Icons.cloud_done_rounded,
          AppColors.success,
          t('Reçu par le serveur le {date}.',
              {'date': dateHeure(rendu.rendusAt!)})
        ),
      PonctualiteRendu.enRetard => (
          Icons.schedule_rounded,
          AppColors.danger,
          t('Reçu par le serveur le {date}, après l\'échéance.',
              {'date': dateHeure(rendu.rendusAt!)})
        ),
      PonctualiteRendu.nonVerifiee => (
          Icons.info_outline_rounded,
          AppColors.amber,
          t(
              'Déposé le {date} selon l\'appareil de l\'étudiant. Cette heure '
              'n\'a pas été vérifiée par le serveur.',
              {'date': dateHeure(rendu.rendusAt!)})
        ),
    };
    final local = rendu.deposeLocalAt;
    // L'écart n'est montré que s'il peut changer la lecture : dépôt hors
    // connexion, fichier lent ou horloge décalée.
    final ecart = local != null &&
        (rendu.rendusAt == null ||
            rendu.rendusAt!.difference(local).abs() >
                const Duration(minutes: 2));
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 18, color: context.encre(couleur)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [
                texte,
                if (ecart)
                  t(
                      'Soumis le {date} selon l\'heure de l\'appareil '
                      '(indicative).',
                      {'date': dateHeure(local)}),
              ].join('\n'),
              style: TextStyle(
                  fontSize: 13, height: 1.4, color: context.textSecondaryColor),
            ),
          ),
        ],
      ),
    );
  }
}
