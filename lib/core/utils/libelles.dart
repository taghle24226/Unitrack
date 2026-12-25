import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../widgets/ui.dart';

/// Rôles d'un établissement, dans l'ordre d'affichage.
const rolesPersonnel = [
  'administrateur', 'direction', 'scolarite', 'pedagogie', //
  'finances', 'recruteur', 'enseignant',
];

String libelleRole(String role) => switch (role) {
      'administrateur' => t('Administrateur'),
      'direction' => t('Direction'),
      'scolarite' => t('Scolarité'),
      'pedagogie' => t('Responsable pédagogique'),
      'finances' => t('Finances'),
      'recruteur' => t('Recruteur'),
      'enseignant' => t('Enseignant'),
      'etudiant' => t('Étudiant'),
      _ => role,
    };

String libellesRoles(Iterable<String> roles) => [
      for (final r in [...rolesPersonnel, 'etudiant'])
        if (roles.contains(r)) libelleRole(r),
    ].join(' · ');

/// Droit délégué à une personne en plus de son rôle.
String libelleDroit(String droit) => switch (droit) {
      'parametres.gerer' => t('Régler l\'établissement'),
      'structure.gerer' => t('Gérer campus, formations et plannings'),
      'membres.gerer' => t('Gérer les accès du personnel'),
      'membres.valider' => t('Valider les demandes d\'accès'),
      'etudiants.lire' => t('Consulter les étudiants'),
      'etudiants.gerer' => t('Inscrire et orienter les étudiants'),
      'admissions.gerer' => t('Traiter les candidatures'),
      'classes.gerer' => t('Gérer les classes'),
      'documents.emettre' => t('Émettre des documents'),
      'rapports.lire' => t('Consulter les statistiques'),
      'abonnement.gerer' => t('Gérer l\'abonnement'),
      'assistance.gerer' => t('Contacter l\'assistance'),
      'export.lire' => t('Exporter les données'),
      'resultats.publier' => t('Publier les résultats'),
      'reclamations.traiter' => t('Traiter les réclamations'),
      'finances.lire' => t('Consulter les frais de scolarité'),
      'finances.gerer' => t('Encaisser les frais de scolarité'),
      'recrutement.consulter' => t('Voir les enseignants disponibles'),
      'recrutement.publier' => t('Publier des offres de vacation'),
      'recrutement.repondre' => t('Échanger avec les enseignants'),
      'recrutement.cv' => t('Ouvrir les CV partagés'),
      'recrutement.affecter' => t('Choisir qui suit un recrutement'),
      'recrutement.cloturer' => t('Clôturer une offre de vacation'),
      'classes.enseigner' => t('Enseigner'),
      'classes.rejoindre' => t('Rejoindre une classe'),
      'reclamations.deposer' => t('Déposer une réclamation'),
      _ => droit,
    };

String libelleModule(String module) => switch (module) {
      'finances' => t('Frais de scolarité'),
      'rapports' => t('Rapports avancés'),
      'automatisations' => t('Automatisations'),
      'multicampus' => t('Plusieurs campus'),
      'assistance' => t('Assistance prioritaire'),
      _ => module,
    };

String libelleDocument(String type) => switch (type) {
      'certificat' => t('Certificat de scolarité'),
      'attestation' => t('Attestation d\'inscription'),
      'carte' => t('Carte d\'étudiant'),
      _ => type,
    };

/// États affichés par la console et l'administration. Chaque couleur est
/// toujours accompagnée de son texte.
(String, Color) etatAffiche(String etat) => switch (etat) {
      // Accès
      'actif' => (t('Actif'), AppColors.success),
      'enAttente' => (t('En attente'), AppColors.warning),
      'suspendu' => (t('Suspendu'), AppColors.danger),
      'refuse' => (t('Refusé'), AppColors.danger),
      'parti' => (t('Parti'), AppColors.textHint),
      'archive' => (t('Archivé'), AppColors.textHint),
      'preparation' => (t('En préparation'), AppColors.warning),
      // Contrats
      'essai' => (t('Essai'), AppColors.indigo),
      'grace' => (t('Délai de grâce'), AppColors.warning),
      'expire' => (t('Expiré'), AppColors.danger),
      'resilie' => (t('Résilié'), AppColors.textHint),
      // Demandes et devis
      'aConfirmer' => (t('Contact à confirmer'), AppColors.warning),
      'confirmee' => (t('À traiter'), AppColors.indigo),
      'devisEnvoye' => (t('Devis envoyé'), AppColors.teal),
      'acceptee' => (t('Acceptée'), AppColors.success),
      'accepte' => (t('Accepté'), AppColors.success),
      'envoye' => (t('Envoyé'), AppColors.teal),
      // Factures et paiements
      'emise' => (t('À régler'), AppColors.warning),
      'partielle' => (t('Réglée en partie'), AppColors.warning),
      'payee' => (t('Réglée'), AppColors.success),
      'annulee' => (t('Annulée'), AppColors.textHint),
      'annule' => (t('Annulé'), AppColors.textHint),
      'declare' => (t('À vérifier'), AppColors.warning),
      'valide' => (t('Validé'), AppColors.success),
      'rejete' => (t('Rejeté'), AppColors.danger),
      'rejetee' => (t('Rejetée'), AppColors.danger),
      'transmis' => (t('Transmis'), AppColors.warning),
      // Scolarité
      'active' => (t('Inscrit'), AppColors.success),
      'sortie' => (t('Sorti'), AppColors.textHint),
      'deposee' => (t('Reçue'), AppColors.indigo),
      'complement' => (t('Complément demandé'), AppColors.warning),
      'admise' => (t('Admise'), AppColors.success),
      'refusee' => (t('Refusée'), AppColors.danger),
      'ouverte' => (t('Ouverte'), AppColors.warning),
      'du' => (t('Dû'), AppColors.warning),
      'partiel' => (t('Réglé en partie'), AppColors.warning),
      'solde' => (t('Soldé'), AppColors.success),
      'demande' => (t('Demande'), AppColors.warning),
      'exclu' => (t('Retiré'), AppColors.danger),
      // Assistance
      'ouvert' => (t('Ouvert'), AppColors.warning),
      'enCours' => (t('En cours'), AppColors.indigo),
      'resolu' => (t('Résolu'), AppColors.success),
      'accorde' => (t('Accordé'), AppColors.success),
      'retire' => (t('Retiré'), AppColors.textHint),
      'simule' => (t('Simulé'), AppColors.textHint),
      'aEnvoyer' => (t('À transmettre'), AppColors.warning),
      _ => (etat, AppColors.textHint),
    };

class EtiquetteEtat extends StatelessWidget {
  final String etat;
  const EtiquetteEtat(this.etat, {super.key});

  @override
  Widget build(BuildContext context) {
    final (texte, couleur) = etatAffiche(etat);
    return Etiquette(texte, couleur: couleur);
  }
}
