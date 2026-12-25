import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/assistant/assistant_screen.dart';
import '../features/aujourdhui/aujourdhui_screen.dart';
import '../features/auth/providers/session_provider.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/session_screens.dart';
import '../features/charge/presentation/charge_screen.dart';
import '../features/charge/presentation/mes_heures_screen.dart';
import '../features/classes/classe_screen.dart';
import '../features/classes/classes_screen.dart';
import '../features/classes/qcm.dart';
import '../features/enseignant/absences/saisir_absences_screen.dart';
import '../features/enseignant/cours/cours_enseignant_screen.dart';
import '../features/enseignant/cours/creer_cours_screen.dart';
import '../features/enseignant/dashboard/dashboard_enseignant_screen.dart';
import '../features/enseignant/devoirs/creer_devoir_screen.dart';
import '../features/enseignant/edt/edt_enseignant_screen.dart';
import '../features/enseignant/notes/saisir_notes_screen.dart';
import '../features/enseignant/profil/profil_enseignant_screen.dart';
import '../features/enseignant/rendus/corriger_rendu_screen.dart';
import '../features/enseignant/rendus/rendus_screen.dart';
import '../features/etablissements/etablissements_screen.dart';
import '../features/etablissements/rejoindre_screen.dart';
import '../features/examens/examens_screen.dart';
import '../features/etudiant/absences/absences_screen.dart';
import '../features/etudiant/bulletin/bulletin_screen.dart';
import '../features/etudiant/chat/chat_list_screen.dart';
import '../features/etudiant/chat/chat_room_screen.dart';
import '../features/etudiant/dashboard/dashboard_etudiant_screen.dart';
import '../features/etudiant/demarches/demarches_screen.dart';
import '../features/etudiant/devoirs/devoirs_screen.dart';
import '../features/etudiant/devoirs/rendu_screen.dart';
import '../features/etudiant/edt/edt_screen.dart';
import '../features/etudiant/ia/prediction_screen.dart';
import '../features/etudiant/ia/simulateur_screen.dart';
import '../features/etudiant/matieres/matiere_detail_screen.dart';
import '../features/etudiant/matieres/matieres_screen.dart';
import '../features/etudiant/notes/notes_screen.dart';
import '../features/etudiant/profil/profil_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/plateforme/assistance_console_screen.dart';
import '../features/plateforme/clients_screen.dart';
import '../features/plateforme/facturation_screen.dart';
import '../features/plateforme/offres_screen.dart';
import '../features/plateforme/parametres_console_screen.dart';
import '../features/plateforme/vue_generale_screen.dart';
import '../features/public/candidature_screen.dart';
import '../features/public/invitation_screen.dart';
import '../features/public/offres_public_screen.dart';
import '../features/public/suivi_screen.dart';
import '../features/recherche/recherche_screen.dart';
import '../features/scolarite/config_calcul/config_calcul_screen.dart';
import '../features/scolarite/credits/credits_screen.dart';
import '../features/scolarite/dashboard/dashboard_scolarite_screen.dart';
import '../features/scolarite/dossiers/demandes_screens.dart';
import '../features/scolarite/dossiers/etudiants_screen.dart';
import '../features/scolarite/dossiers/frais_screen.dart';
import '../features/scolarite/edt_publish/publier_edt_screen.dart';
import '../features/scolarite/etablissement/assistance_screen.dart';
import '../features/scolarite/etablissement/reglages_screens.dart';
import '../features/scolarite/etablissement/structure_screen.dart';
import '../features/scolarite/profil/profil_scolarite_screen.dart';
import '../features/scolarite/resultats/publier_resultats_screen.dart';
import '../features/scolarite/statistiques/statistiques_screen.dart';
import '../features/scolarite/utilisateurs/utilisateurs_screen.dart';
import '../features/settings/settings_screen.dart';
import '../models/promo.dart';
import '../models/user_model.dart';
import 'constants/app_routes.dart';
import 'l10n/langue.dart';
import 'providers/donnees_providers.dart';
import 'widgets/responsive_scaffold.dart';
import 'widgets/ui.dart';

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

/// Pages réglées par promotion : elles attendent le catalogue de
/// l'établissement, et expliquent quoi faire s'il est vide.
class AvecPromos extends ConsumerWidget {
  final Widget Function(List<Promo> promos) page;
  const AvecPromos(this.page, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final promos = ref.watch(promosProvider);
    final liste = promos.valueOrNull;
    if (liste != null && liste.isNotEmpty) return page(liste);
    final gere =
        ref.watch(currentUserProvider).valueOrNull?.peut('structure.gerer') ??
            false;
    return Scaffold(
      appBar: barreApp(t('Formations'), accueil: AppRoutes.dashboardScolarite),
      body: VueAsync(
        valeur: promos,
        reessayer: () => ref.invalidate(filieresProvider),
        contenu: (_) => EtatVide(
          icone: Icons.account_tree_rounded,
          titre: t('Aucune formation ouverte'),
          message: t('Ajoutez une filière et ses niveaux pour continuer.'),
          action: gere
              ? FilledButton(
                  onPressed: () => context.ouvrir(AppRoutes.structure),
                  child: Text(t('Ajouter une formation')))
              : null,
        ),
      ),
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ValueNotifier(0);
  ref.listen(currentUserProvider, (_, __) => notifier.value++);
  ref.onDispose(notifier.dispose);

  final router = GoRouter(
    observers: [ref.watch(suiviEcransProvider)],
    initialLocation: AppRoutes.splash,
    refreshListenable: notifier,
    redirect: (_, state) => redirection(
        ref.read(currentUserProvider), state.matchedLocation,
        suite: state.uri.queryParameters['suite'],
        adresse: state.uri.toString()),
    errorBuilder: (_, __) => const PageIntrouvable(),
    routes: [
      // ── Auth ──────────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: AppRoutes.login,
          builder: (_, state) =>
              LoginScreen(suite: state.uri.queryParameters['suite'])),
      GoRoute(
          path: AppRoutes.register, builder: (_, __) => const RegisterScreen()),
      GoRoute(
          path: AppRoutes.forgotPassword,
          builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(
          path: AppRoutes.sansPromotion,
          builder: (_, __) => const SansPromotionScreen()),
      GoRoute(
          path: AppRoutes.etablissements,
          builder: (_, __) => const EtablissementsScreen()),
      GoRoute(
          path: AppRoutes.rejoindre,
          builder: (_, state) =>
              RejoindreScreen(code: state.uri.queryParameters['code'] ?? '')),
      GoRoute(
          path: AppRoutes.invitation,
          builder: (_, state) =>
              InvitationScreen(jeton: state.pathParameters['jeton']!)),
      GoRoute(
          path: AppRoutes.settings, builder: (_, __) => const SettingsScreen()),
      GoRoute(
          path: AppRoutes.notifications,
          builder: (_, __) => const NotificationsScreen()),

      // ── Pages publiques ───────────────────────────────────────────────
      GoRoute(
          path: AppRoutes.offres,
          builder: (_, __) => const OffresPublicScreen()),
      GoRoute(
          path: AppRoutes.suiviDemande,
          builder: (_, state) => SuiviScreen(dossier: (
                id: state.uri.queryParameters['dossier'] ?? '',
                cle: state.uri.queryParameters['cle'] ?? ''
              ))),
      GoRoute(
          path: AppRoutes.candidature,
          builder: (_, state) =>
              CandidatureScreen(code: state.uri.queryParameters['code'] ?? '')),
      GoRoute(
          path: AppRoutes.verifier,
          builder: (_, state) =>
              VerifierScreen(code: state.uri.queryParameters['code'] ?? '')),

      // ── Console du propriétaire ───────────────────────────────────────
      GoRoute(
          path: AppRoutes.console,
          builder: (_, __) => const VueGeneraleScreen()),
      GoRoute(
          path: AppRoutes.consoleEtablissements,
          builder: (_, __) => const ClientsScreen()),
      GoRoute(
          path: AppRoutes.consoleEtablissement,
          builder: (_, state) => ClientScreen(id: state.pathParameters['id']!)),
      GoRoute(
          path: AppRoutes.consoleOffres,
          builder: (_, state) =>
              OffresConsoleScreen(vue: state.uri.queryParameters['vue'])),
      GoRoute(
          path: AppRoutes.consoleDemande,
          builder: (_, state) =>
              DemandeScreen(id: state.pathParameters['id']!)),
      GoRoute(
          path: AppRoutes.consoleFacturation,
          builder: (_, state) =>
              FacturationScreen(vue: state.uri.queryParameters['vue'])),
      GoRoute(
          path: AppRoutes.consoleFacture,
          builder: (_, state) =>
              FactureScreen(id: state.pathParameters['id']!)),
      GoRoute(
          path: AppRoutes.consoleAssistance,
          builder: (_, __) => const AssistanceConsoleScreen()),
      GoRoute(
          path: AppRoutes.consoleTicket,
          builder: (_, state) => TicketConsoleScreen(
              inst: state.pathParameters['inst']!,
              id: state.pathParameters['id']!)),
      GoRoute(
          path: AppRoutes.consoleParametres,
          builder: (_, state) =>
              ParametresConsoleScreen(vue: state.uri.queryParameters['vue'])),

      // ── Étudiant ──────────────────────────────────────────────────────
      GoRoute(
          path: AppRoutes.dashboardEtudiant,
          builder: (_, __) => const DashboardEtudiantScreen()),
      GoRoute(
          path: AppRoutes.aujourdhui,
          builder: (_, __) => const AujourdhuiScreen()),
      GoRoute(
          path: AppRoutes.recherche,
          builder: (_, __) => const RechercheScreen()),
      GoRoute(
          path: AppRoutes.assistant,
          builder: (_, state) => AssistantScreen(
              classeId: state.uri.queryParameters['classe'] ?? '')),
      GoRoute(
          path: AppRoutes.matieres, builder: (_, __) => const MatieresScreen()),
      GoRoute(
          path: AppRoutes.devoirs, builder: (_, __) => const DevoirsScreen()),
      GoRoute(path: AppRoutes.notes, builder: (_, __) => const NotesScreen()),
      GoRoute(
          path: AppRoutes.absences, builder: (_, __) => const AbsencesScreen()),
      GoRoute(path: AppRoutes.edt, builder: (_, __) => const EdtScreen()),
      GoRoute(
          path: AppRoutes.chatList, builder: (_, __) => const ChatListScreen()),
      GoRoute(
        path: AppRoutes.chatRoom,
        builder: (_, state) =>
            ChatRoomScreen(salleId: state.pathParameters['id']!),
      ),
      GoRoute(
          path: AppRoutes.bulletin, builder: (_, __) => const BulletinScreen()),
      GoRoute(
          path: AppRoutes.prediction,
          builder: (_, __) => const PredictionScreen()),
      GoRoute(
          path: AppRoutes.simulateur,
          builder: (_, __) => const SimulateurScreen()),
      GoRoute(
        path: AppRoutes.rendu,
        builder: (_, state) => RenduScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.matiereDetail,
        builder: (_, state) =>
            MatiereDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(path: AppRoutes.profil, builder: (_, __) => const ProfilScreen()),

      GoRoute(
          path: AppRoutes.classesEtudiant,
          builder: (_, state) => ClassesScreen(
              code: state.uri.queryParameters['code'] ?? '',
              etablissement: state.uri.queryParameters['etablissement'] ?? '')),
      GoRoute(
          path: '${AppRoutes.classesEtudiant}/:id',
          builder: (_, state) => ClasseScreen(id: state.pathParameters['id']!)),
      GoRoute(
          path: AppRoutes.demarches,
          builder: (_, __) => const DemarchesScreen()),

      // ── Enseignant ────────────────────────────────────────────────────
      GoRoute(
          path: AppRoutes.dashboardEnseignant,
          builder: (_, __) => const DashboardEnseignantScreen()),
      GoRoute(
          path: AppRoutes.coursEnseignant,
          builder: (_, __) => const CoursEnseignantScreen()),
      GoRoute(
          path: AppRoutes.rechercheEnseignant,
          builder: (_, __) => const RechercheScreen()),
      GoRoute(
          path: AppRoutes.mesHeures,
          builder: (_, __) => const MesHeuresScreen()),
      GoRoute(path: AppRoutes.rendus, builder: (_, __) => const RendusScreen()),
      GoRoute(
          path: AppRoutes.notesEnseignant,
          builder: (_, __) => const SaisirNotesScreen()),
      GoRoute(
          path: AppRoutes.absencesEnseignant,
          builder: (_, __) => const SaisirAbsencesScreen()),
      GoRoute(
          path: AppRoutes.creerCours,
          builder: (_, state) => CreerCoursScreen(
              classeId: state.uri.queryParameters['classe'] ?? '')),
      GoRoute(
          path: AppRoutes.creerDevoir,
          builder: (_, state) => CreerDevoirScreen(
              classeId: state.uri.queryParameters['classe'] ?? '')),
      GoRoute(
        path: AppRoutes.corrigerRendu,
        builder: (_, state) =>
            CorrigerRenduScreen(renduId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.saisirNotes,
        builder: (_, state) =>
            SaisirNotesScreen(matiereId: state.pathParameters['matiereId']!),
      ),
      GoRoute(
        path: AppRoutes.saisirAbsences,
        builder: (_, state) =>
            SaisirAbsencesScreen(matiereId: state.pathParameters['matiereId']!),
      ),
      GoRoute(
          path: AppRoutes.edtEnseignant,
          builder: (_, __) => const EdtEnseignantScreen()),
      GoRoute(
          path: AppRoutes.profilEnseignant,
          builder: (_, __) => const ProfilEnseignantScreen()),

      GoRoute(
          path: AppRoutes.classesEnseignant,
          builder: (_, __) => const ClassesScreen()),
      GoRoute(
          path: '${AppRoutes.classesEnseignant}/:id/qcm',
          builder: (_, state) =>
              CreerQcmScreen(classeId: state.pathParameters['id']!)),
      GoRoute(
          path: '${AppRoutes.classesEnseignant}/:id',
          builder: (_, state) => ClasseScreen(id: state.pathParameters['id']!)),

      // ── Scolarité ─────────────────────────────────────────────────────
      GoRoute(
          path: AppRoutes.dashboardScolarite,
          builder: (_, __) => const DashboardScolariteScreen()),
      GoRoute(
          path: AppRoutes.configCalcul,
          builder: (_, __) => const ConfigCalculScreen()),
      GoRoute(
          path: AppRoutes.credits,
          builder: (_, __) => AvecPromos((p) => CreditsScreen(promos: p))),
      GoRoute(
          path: AppRoutes.publierResultats,
          builder: (_, state) => AvecPromos((p) => PublierResultatsScreen(
                promos: p,
                promo: Promo.depuisId(state.uri.queryParameters['promo'] ?? ''),
                semestre: state.uri.queryParameters['semestre'],
              ))),
      GoRoute(
          path: AppRoutes.publierEdt,
          builder: (_, state) => AvecPromos((p) => PublierEdtScreen(
                promos: p,
                promo: Promo.depuisId(state.uri.queryParameters['promo'] ?? ''),
                jour: int.tryParse(state.uri.queryParameters['jour'] ?? ''),
              ))),
      GoRoute(
          path: AppRoutes.examens, builder: (_, __) => const ExamensScreen()),
      GoRoute(path: AppRoutes.charge, builder: (_, __) => const ChargeScreen()),
      GoRoute(
          path: AppRoutes.utilisateurs,
          builder: (_, state) => UtilisateursScreen(
              enAttente: state.uri.queryParameters['filtre'] == 'attente')),
      GoRoute(
          path: AppRoutes.statistiques,
          builder: (_, __) => AvecPromos((p) => StatistiquesScreen(promos: p))),
      GoRoute(
          path: AppRoutes.profilScolarite,
          builder: (_, __) => const ProfilScolariteScreen()),
      GoRoute(
          path: AppRoutes.etudiantsScolarite,
          builder: (_, __) => const EtudiantsScreen()),
      GoRoute(
          path: '${AppRoutes.etudiantsScolarite}/import',
          builder: (_, __) => const ImportEtudiantsScreen()),
      GoRoute(
          path: '${AppRoutes.etudiantsScolarite}/:matricule',
          builder: (_, state) =>
              EtudiantScreen(matricule: state.pathParameters['matricule']!)),
      GoRoute(
          path: AppRoutes.candidatures,
          builder: (_, __) => const CandidaturesScreen()),
      GoRoute(
          path: AppRoutes.documents,
          builder: (_, __) => const DocumentsScreen()),
      GoRoute(
          path: AppRoutes.reclamations,
          builder: (_, __) => const ReclamationsScreen()),
      GoRoute(path: AppRoutes.frais, builder: (_, __) => const FraisScreen()),
      GoRoute(
          path: AppRoutes.structure,
          builder: (_, state) =>
              StructureScreen(vue: state.uri.queryParameters['vue'])),
      GoRoute(
          path: AppRoutes.parametres,
          builder: (_, __) => const ParametresScreen()),
      GoRoute(
          path: AppRoutes.demarrage,
          builder: (_, __) => const DemarrageScreen()),
      GoRoute(
          path: AppRoutes.abonnement,
          builder: (_, __) => const AbonnementScreen()),
      GoRoute(
          path: AppRoutes.assistance,
          builder: (_, __) => const AssistanceScreen()),
      GoRoute(
          path: '${AppRoutes.assistance}/:id',
          builder: (_, state) => TicketScreen(id: state.pathParameters['id']!)),
      GoRoute(path: AppRoutes.export, builder: (_, __) => const ExportScreen()),
      GoRoute(
          path: AppRoutes.classesScolarite,
          builder: (_, __) => const ClassesScreen()),
      GoRoute(
          path: '${AppRoutes.classesScolarite}/:id',
          builder: (_, state) => ClasseScreen(id: state.pathParameters['id']!)),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class PageIntrouvable extends StatelessWidget {
  const PageIntrouvable({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: EtatVide(
          icone: Icons.link_off_rounded,
          titre: t('Page introuvable'),
          action: OutlinedButton(
            onPressed: () => context.go(AppRoutes.splash),
            child: Text(t('Retour à l\'accueil')),
          ),
        ),
      );
}
