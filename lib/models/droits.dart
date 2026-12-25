/// Rôles et droits d'un établissement.
///
/// Miroir de `functions/src/droits.json`, qui fait foi : le serveur et les
/// règles vérifient chaque opération. Ici, la table sert seulement à ne pas
/// proposer ce qui serait refusé. Un test compare les deux.
abstract final class Droits {
  static const parRole = <String, Set<String>>{
    'administrateur': {
      'parametres.gerer',
      'structure.gerer',
      'membres.gerer',
      'etudiants.lire',
      'etudiants.gerer',
      'admissions.gerer',
      'classes.gerer',
      'documents.emettre',
      'rapports.lire',
      'abonnement.gerer',
      'assistance.gerer',
      'export.lire',
      'recrutement.affecter'
    },
    'direction': {
      'etudiants.lire',
      'rapports.lire',
      'finances.lire',
      'reclamations.traiter',
      'export.lire'
    },
    'scolarite': {
      'structure.gerer',
      'membres.valider',
      'etudiants.lire',
      'etudiants.gerer',
      'admissions.gerer',
      'classes.gerer',
      'documents.emettre',
      'resultats.publier',
      'reclamations.traiter',
      'rapports.lire',
      'export.lire'
    },
    'pedagogie': {
      'structure.gerer',
      'etudiants.lire',
      'classes.gerer',
      'reclamations.traiter',
      'rapports.lire'
    },
    'finances': {
      'etudiants.lire',
      'finances.lire',
      'finances.gerer',
      'rapports.lire'
    },
    'recruteur': {
      'recrutement.consulter',
      'recrutement.publier',
      'recrutement.repondre',
      'recrutement.cv',
      'recrutement.cloturer'
    },
    'enseignant': {'classes.enseigner'},
    'etudiant': {'classes.rejoindre', 'reclamations.deposer'},
  };

  static Set<String> de(Iterable<String> roles, Iterable<String> plus) => {
        for (final r in roles) ...?parRole[r],
        ...plus,
      };
}
