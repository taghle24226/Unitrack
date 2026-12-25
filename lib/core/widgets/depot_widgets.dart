import 'package:flutter/material.dart';

import '../../models/rendu_model.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../utils/dates.dart';
import 'note_widgets.dart';
import 'ui.dart';

String libelleTravail(EtatTravail e) => switch (e) {
      EtatTravail.aFaire => t('À rendre'),
      EtatTravail.manquant => t('En retard'),
      EtatTravail.aReprendre => t('À reprendre'),
      EtatTravail.enAttente => t('Envoi en attente'),
      EtatTravail.envoye => t('Déposé'),
      EtatTravail.enRetard => t('Reçu en retard'),
      EtatTravail.corrige => t('Corrigé'),
    };

Color couleurTravail(EtatTravail e) => switch (e) {
      EtatTravail.aFaire || EtatTravail.enAttente => AppColors.amber,
      EtatTravail.manquant || EtatTravail.enRetard => AppColors.danger,
      EtatTravail.aReprendre => AppColors.indigo,
      EtatTravail.envoye || EtatTravail.corrige => AppColors.success,
    };

/// La coche est réservée à ce que le serveur a bien reçu.
IconData iconeTravail(EtatTravail e) => switch (e) {
      EtatTravail.aFaire => Icons.assignment_rounded,
      EtatTravail.manquant || EtatTravail.enRetard => Icons.schedule_rounded,
      EtatTravail.aReprendre => Icons.replay_rounded,
      EtatTravail.enAttente => Icons.cloud_upload_rounded,
      EtatTravail.envoye || EtatTravail.corrige => Icons.check_circle_rounded,
    };

/// Le même état avec les mots de l'enseignant : un travail reçu l'attend.
class EtiquetteCorrection extends StatelessWidget {
  final EtatTravail etat;
  final double? note;
  const EtiquetteCorrection(this.etat, {super.key, this.note});

  @override
  Widget build(BuildContext context) => EtiquetteTravail(etat,
      note: note,
      couleur: switch (etat) {
        EtatTravail.aFaire => AppColors.textHint,
        EtatTravail.envoye => AppColors.amber,
        _ => null,
      },
      libelle: switch (etat) {
        EtatTravail.aFaire => t('Pas encore rendu'),
        EtatTravail.manquant => t('Manquant'),
        EtatTravail.aReprendre => t('Retourné'),
        EtatTravail.envoye => t('À corriger'),
        _ => null,
      });
}

/// État d'un travail en un mot, ou sa note une fois corrigé. [libelle] :
/// d'autres mots pour la même règle, côté enseignant.
class EtiquetteTravail extends StatelessWidget {
  final EtatTravail etat;
  final double? note;
  final String? libelle;
  final Color? couleur;
  const EtiquetteTravail(this.etat,
      {super.key, this.note, this.libelle, this.couleur});

  @override
  Widget build(BuildContext context) => etat == EtatTravail.corrige
      ? PastilleNote(note)
      : Etiquette(libelle ?? libelleTravail(etat),
          couleur: couleur ?? couleurTravail(etat),
          icone: switch (etat) {
            EtatTravail.enAttente || EtatTravail.enRetard => iconeTravail(etat),
            _ => null,
          });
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
