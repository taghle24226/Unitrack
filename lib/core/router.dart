import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'l10n/langue.dart';
import '../models/promo.dart';
import '../models/user_model.dart';
import 'constants/app_routes.dart';
import '../features/auth/providers/session_provider.dart';
import '../features/assistant/assistant_screen.dart';
import '../features/aujourdhui/aujourdhui_screen.dart';
import '../features/auth/screens/session_screens.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/etudiant/dashboard/dashboard_etudiant_screen.dart';
import '../features/etudiant/matieres/matieres_screen.dart';
import '../features/etudiant/devoirs/devoirs_screen.dart';
import '../features/etudiant/notes/notes_screen.dart';
import '../features/etudiant/absences/absences_screen.dart';
import '../features/etudiant/edt/edt_screen.dart';
import '../features/etudiant/chat/chat_list_screen.dart';
import '../features/etudiant/chat/chat_room_screen.dart';
import '../features/etudiant/bulletin/bulletin_screen.dart';
import '../features/etudiant/ia/prediction_screen.dart';
import '../features/etudiant/ia/simulateur_screen.dart';
import '../features/etudiant/devoirs/rendu_screen.dart';
import '../features/etudiant/matieres/matiere_detail_screen.dart';
import '../features/etudiant/profil/profil_screen.dart';
import '../features/enseignant/dashboard/dashboard_enseignant_screen.dart';
import '../features/enseignant/cours/cours_enseignant_screen.dart';
import '../features/enseignant/cours/creer_cours_screen.dart';
import '../features/enseignant/devoirs/creer_devoir_screen.dart';
import '../features/enseignant/rendus/corriger_rendu_screen.dart';
import '../features/enseignant/rendus/rendus_screen.dart';
import '../features/enseignant/notes/saisir_notes_screen.dart';
import '../features/enseignant/absences/saisir_absences_screen.dart';
import '../features/enseignant/edt/edt_enseignant_screen.dart';
import '../features/enseignant/profil/profil_enseignant_screen.dart';
import '../features/scolarite/dashboard/dashboard_scolarite_screen.dart';
import '../features/scolarite/config_calcul/config_calcul_screen.dart';
import '../features/scolarite/credits/credits_screen.dart';
import '../features/scolarite/resultats/publier_resultats_screen.dart';
import '../features/scolarite/edt_publish/publier_edt_screen.dart';
import '../features/scolarite/utilisateurs/utilisateurs_screen.dart';
import '../features/scolarite/statistiques/statistiques_screen.dart';
import '../features/scolarite/profil/profil_scolarite_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/recherche/recherche_screen.dart';
import '../features/settings/settings_screen.dart';
import 'widgets/responsive_scaffold.dart';
import 'widgets/ui.dart';

String accueilDe(UserRole role) => switch (role) {
      UserRole.etudiant => AppRoutes.dashboardEtudiant,
      UserRole.enseignant => AppRoutes.dashboardEnseignant,
      UserRole.scolarite => AppRoutes.dashboardScolarite,
    };

/// Rôle exigé par une adresse, `null` si elle est ouverte à tous les connectés.
UserRole? roleRequis(String chemin) {
  if (chemin.startsWith('/etudiant') || chemin.startsWith('/chat')) {
    return UserRole.etudiant;
  }
  if (chemin.startsWith('/enseignant')) return UserRole.enseignant;
  if (chemin.startsWith('/scolarite')) return UserRole.scolarite;
  return null;
}

const _ecransConnexion = {
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
};

/// Décide de la redirection selon la session. `null` : on reste sur [chemin].
///
/// [suite] est l'adresse demandée avant l'écran de démarrage : sur le web,
/// un favori ou un rechargement de page ramène ainsi à la bonne page.
String? redirection(AsyncValue<UserModel?> session, String chemin,
    {String? suite}) {
  // Les réglages (thème, langue) sont utiles avant même de se connecter.
  if (chemin == AppRoutes.settings) return null;

  if (!session.hasValue) {
    if (_ecransConnexion.contains(chemin)) return null;
    if (chemin == AppRoutes.splash) return null;
    return Uri(path: AppRoutes.splash, queryParameters: {'suite': chemin})
        .toString();
  }

  // Seule une adresse interne est suivie : jamais « //autre-site ».
  if (chemin == AppRoutes.splash &&
      suite != null &&
      suite.startsWith('/') &&
      !suite.startsWith('//') &&
      suite != AppRoutes.splash) {
    return redirection(session, suite) ?? suite;
  }

  final user = session.value;
  if (user == null) {
    return _ecransConnexion.contains(chemin) ? null : AppRoutes.login;
  }
  if (!user.compteValide) {
    return chemin == AppRoutes.compteEnAttente
        ? null
        : AppRoutes.compteEnAttente;
  }
  if (user.role == UserRole.etudiant && Promo.de(user) == null) {
    return chemin == AppRoutes.completerProfil
        ? null
        : AppRoutes.completerProfil;
  }

  final requis = roleRequis(chemin);
  if (requis == null && chemin == AppRoutes.notifications) return null;
  return requis == user.role ? null : accueilDe(user.role);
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
        suite: state.uri.queryParameters['suite']),
    errorBuilder: (_, __) => const PageIntrouvable(),
    routes: [
      // ── Auth ──────────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: AppRoutes.compteEnAttente,
          builder: (_, __) => const CompteEnAttenteScreen()),
      GoRoute(
          path: AppRoutes.completerProfil,
          builder: (_, __) => const CompleterProfilScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: AppRoutes.register, builder: (_, __) => const RegisterScreen()),
      GoRoute(
          path: AppRoutes.forgotPassword,
          builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(
          path: AppRoutes.settings, builder: (_, __) => const SettingsScreen()),
      GoRoute(
          path: AppRoutes.notifications,
          builder: (_, __) => const NotificationsScreen()),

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
          builder: (_, __) => const AssistantScreen()),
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
      GoRoute(path: AppRoutes.rendus, builder: (_, __) => const RendusScreen()),
      GoRoute(
          path: AppRoutes.notesEnseignant,
          builder: (_, __) => const SaisirNotesScreen()),
      GoRoute(
          path: AppRoutes.absencesEnseignant,
          builder: (_, __) => const SaisirAbsencesScreen()),
      GoRoute(
          path: AppRoutes.creerCours,
          builder: (_, __) => const CreerCoursScreen()),
      GoRoute(
          path: AppRoutes.creerDevoir,
          builder: (_, __) => const CreerDevoirScreen()),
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

      // ── Scolarité ─────────────────────────────────────────────────────
      GoRoute(
          path: AppRoutes.dashboardScolarite,
          builder: (_, __) => const DashboardScolariteScreen()),
      GoRoute(
          path: AppRoutes.configCalcul,
          builder: (_, __) => const ConfigCalculScreen()),
      GoRoute(
          path: AppRoutes.credits, builder: (_, __) => const CreditsScreen()),
      GoRoute(
          path: AppRoutes.publierResultats,
          builder: (_, state) => PublierResultatsScreen(
                promo: Promo.depuisId(state.uri.queryParameters['promo'] ?? ''),
                semestre: state.uri.queryParameters['semestre'],
              )),
      GoRoute(
          path: AppRoutes.publierEdt,
          builder: (_, state) => PublierEdtScreen(
                promo: Promo.depuisId(state.uri.queryParameters['promo'] ?? ''),
                jour: int.tryParse(state.uri.queryParameters['jour'] ?? ''),
              )),
      GoRoute(
          path: AppRoutes.utilisateurs,
          builder: (_, state) => UtilisateursScreen(
              enAttente: state.uri.queryParameters['filtre'] == 'attente')),
      GoRoute(
          path: AppRoutes.statistiques,
          builder: (_, __) => const StatistiquesScreen()),
      GoRoute(
          path: AppRoutes.profilScolarite,
          builder: (_, __) => const ProfilScolariteScreen()),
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
