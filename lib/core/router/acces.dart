import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/promo.dart';
import '../../models/user_model.dart';
import '../constants/app_routes.dart';

// Qui peut ouvrir quoi. Règles pures, testées sans écran.

String accueilDe(UserRole role) => switch (role) {
      UserRole.etudiant => AppRoutes.dashboardEtudiant,
      UserRole.enseignant => AppRoutes.dashboardEnseignant,
      UserRole.scolarite => AppRoutes.dashboardScolarite,
    };

/// Première page après la connexion.
String accueilConnecte(UserModel user) => user.institutionId.isNotEmpty
    ? accueilDe(user.role)
    : user.plateforme.isNotEmpty
        ? accueilConsole(user)
        : AppRoutes.etablissements;

/// Rôle exigé par une adresse, `null` si elle est ouverte à tous les connectés.
UserRole? roleRequis(String chemin) {
  if (chemin.startsWith('/etudiant') || chemin.startsWith('/chat')) {
    return UserRole.etudiant;
  }
  if (chemin.startsWith('/enseignant')) return UserRole.enseignant;
  if (chemin.startsWith('/scolarite')) return UserRole.scolarite;
  return null;
}

/// Droits qui ouvrent une page de l'administration : un seul suffit. Le serveur
/// et les règles les vérifient aussi à chaque opération.
const droitsPages = <String, Set<String>>{
  AppRoutes.utilisateurs: {'membres.gerer', 'membres.valider'},
  AppRoutes.etudiantsScolarite: {'etudiants.lire'},
  AppRoutes.candidatures: {'admissions.gerer'},
  AppRoutes.structure: {'structure.gerer'},
  AppRoutes.credits: {'structure.gerer'},
  AppRoutes.publierEdt: {'structure.gerer'},
  AppRoutes.examens: {'structure.gerer'},
  AppRoutes.charge: {'structure.gerer'},
  AppRoutes.configCalcul: {'resultats.publier'},
  AppRoutes.publierResultats: {'resultats.publier'},
  AppRoutes.statistiques: {'rapports.lire'},
  AppRoutes.classesScolarite: {'classes.gerer'},
  AppRoutes.documents: {'documents.emettre'},
  AppRoutes.reclamations: {'reclamations.traiter'},
  AppRoutes.frais: {'finances.lire'},
  AppRoutes.parametres: {'parametres.gerer'},
  AppRoutes.demarrage: {'parametres.gerer'},
  AppRoutes.abonnement: {'abonnement.gerer'},
  AppRoutes.assistance: {'assistance.gerer'},
  AppRoutes.export: {'export.lire'},
  AppRoutes.recrutement: {
    'recrutement.consulter', 'recrutement.publier', 'recrutement.repondre', //
    'recrutement.affecter', 'membres.gerer', 'parametres.gerer',
  },
};

bool peutOuvrir(UserModel user, String chemin) =>
    droitsPages.entries.every((e) =>
        !(chemin == e.key || chemin.startsWith('${e.key}/')) ||
        user.peutUn(e.value));

/// Permissions de l'équipe UniTrack qui ouvrent chaque groupe de la console.
const permissionsConsole = <String, Set<String>>{
  AppRoutes.consoleEtablissements: {
    'etablissements',
    'facturation',
    'assistance'
  },
  AppRoutes.consoleOffres: {'offres', 'facturation'},
  AppRoutes.consoleFacturation: {'facturation'},
  AppRoutes.consoleAssistance: {'assistance'},
  AppRoutes.consoleReseau: {'assistance'},
  AppRoutes.consoleParametres: {'audit', 'etablissements'},
};

bool peutConsole(UserModel user, String chemin) {
  if (user.plateforme.contains('proprietaire')) return true;
  // La vue générale ne montre que des montants et des contrats.
  if (chemin == AppRoutes.console)
    return user.plateforme.contains('facturation');
  return permissionsConsole.entries.every((e) =>
      !(chemin == e.key || chemin.startsWith('${e.key}/')) ||
      user.plateforme.any(e.value.contains));
}

/// Première page de la console ouverte à ce membre de l'équipe.
String accueilConsole(UserModel user) => [
      AppRoutes.console,
      ...permissionsConsole.keys,
    ].firstWhere((c) => peutConsole(user, c),
        orElse: () => AppRoutes.etablissements);

const _ecransConnexion = {
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
};

/// Pages utiles sans compte.
bool _publique(String chemin) =>
    chemin == AppRoutes.settings ||
    chemin == AppRoutes.offres ||
    chemin == AppRoutes.suiviDemande ||
    chemin == AppRoutes.candidature ||
    chemin == AppRoutes.verifier ||
    chemin.startsWith('/invitation/');

/// Décide de la redirection selon la session. `null` : on reste sur [chemin].
///
/// [suite] est l'adresse demandée avant l'écran de démarrage ou la connexion :
/// sur le web, un favori ou un rechargement ramène ainsi à la bonne page.
/// [adresse] est l'adresse complète, avec ses paramètres.
String? redirection(AsyncValue<UserModel?> session, String chemin,
    {String? suite, String? adresse}) {
  if (_publique(chemin)) return null;
  String avec(String route) =>
      Uri(path: route, queryParameters: {'suite': adresse ?? chemin})
          .toString();

  if (!session.hasValue) {
    return _ecransConnexion.contains(chemin) || chemin == AppRoutes.splash
        ? null
        : avec(AppRoutes.splash);
  }

  final user = session.value;
  final deconnecte = user == null;
  // Seule une adresse interne est suivie : jamais « //autre-site ».
  if ((chemin == AppRoutes.splash ||
          (!deconnecte && _ecransConnexion.contains(chemin))) &&
      suite != null &&
      suite.startsWith('/') &&
      !suite.startsWith('//')) {
    final voulu = Uri.tryParse(suite)?.path ?? '';
    if (voulu.isNotEmpty &&
        voulu != AppRoutes.splash &&
        !(deconnecte && _ecransConnexion.contains(voulu))) {
      return redirection(session, voulu, adresse: suite) ?? suite;
    }
  }

  if (deconnecte) {
    if (_ecransConnexion.contains(chemin)) return null;
    // Une invitation, d'établissement ou de classe, doit survivre à la
    // connexion.
    final invitation = chemin == AppRoutes.rejoindre ||
        (chemin == AppRoutes.classesEtudiant &&
            (adresse ?? '').contains('code='));
    return invitation ? avec(AppRoutes.login) : AppRoutes.login;
  }

  if (chemin == AppRoutes.etablissements || chemin == AppRoutes.rejoindre) {
    return null;
  }
  if (chemin == AppRoutes.console || chemin.startsWith('/platform/')) {
    if (user.plateforme.isEmpty) return accueilConnecte(user);
    return peutConsole(user, chemin) ? null : accueilConsole(user);
  }
  // Aucun établissement ouvert : aucune donnée à montrer.
  if (user.institutionId.isEmpty) return accueilConnecte(user);
  if (user.role == UserRole.etudiant && Promo.de(user) == null) {
    return chemin == AppRoutes.sansPromotion ? null : AppRoutes.sansPromotion;
  }

  final requis = roleRequis(chemin);
  if (requis == null && chemin == AppRoutes.notifications) return null;
  return requis == user.role && peutOuvrir(user, chemin)
      ? null
      : accueilDe(user.role);
}
