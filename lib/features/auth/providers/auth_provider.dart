import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../models/user_model.dart';
import '../../../services/auth_service.dart';
import '../../../core/constants/app_routes.dart';
import '../screens/login_screen.dart';
import '../screens/register_screen.dart';
import '../screens/forgot_password_screen.dart';
import '../../etudiant/dashboard/dashboard_etudiant_screen.dart';
import '../../etudiant/matieres/matieres_screen.dart';
import '../../etudiant/devoirs/devoirs_screen.dart';
import '../../etudiant/notes/notes_screen.dart';
import '../../etudiant/absences/absences_screen.dart';
import '../../etudiant/edt/edt_screen.dart';
import '../../etudiant/chat/chat_list_screen.dart';
import '../../etudiant/chat/chat_room_screen.dart';
import '../../etudiant/bulletin/bulletin_screen.dart';
import '../../etudiant/ia/prediction_screen.dart';
import '../../etudiant/ia/simulateur_screen.dart';
import '../../etudiant/devoirs/rendu_screen.dart';
import '../../etudiant/matieres/matiere_detail_screen.dart';
import '../../etudiant/profil/profil_screen.dart';
import '../../enseignant/dashboard/dashboard_enseignant_screen.dart';
import '../../enseignant/cours/creer_cours_screen.dart';
import '../../enseignant/devoirs/creer_devoir_screen.dart';
import '../../enseignant/rendus/corriger_rendu_screen.dart';
import '../../enseignant/notes/saisir_notes_screen.dart';
import '../../enseignant/absences/saisir_absences_screen.dart';
import '../../enseignant/edt/edt_enseignant_screen.dart';
import '../../enseignant/profil/profil_enseignant_screen.dart';
import '../../scolarite/dashboard/dashboard_scolarite_screen.dart';
import '../../scolarite/config_calcul/config_calcul_screen.dart';
import '../../scolarite/credits/credits_screen.dart';
import '../../scolarite/resultats/publier_resultats_screen.dart';
import '../../scolarite/edt_publish/publier_edt_screen.dart';
import '../../scolarite/profil/profil_scolarite_screen.dart';
import '../../notifications/notifications_screen.dart';
import '../../settings/settings_screen.dart';

// Service singleton
final authServiceProvider = Provider((ref) => AuthService());

// Stream de l'utilisateur courant — réactif, mis en cache automatiquement
final currentUserProvider = StreamProvider<UserModel?>((ref) {
  final auth = ref.watch(authServiceProvider);
  return auth.userStream;
});

// Router réactif — écoute le stream sans appel Firestore supplémentaire
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _AuthNotifier(ref);

  return GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: notifier,
    redirect: (context, state) {
      final userState = ref.read(currentUserProvider);
      final isLoading = userState.isLoading;
      if (isLoading) return null;

      final user = userState.valueOrNull;
      final location = state.matchedLocation;

      const publicRoutes = [
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.forgotPassword,
      ];

      if (user == null && !publicRoutes.contains(location)) {
        return AppRoutes.login;
      }

      if (user != null && publicRoutes.contains(location)) {
        return switch (user.role) {
          UserRole.etudiant   => AppRoutes.dashboardEtudiant,
          UserRole.enseignant => AppRoutes.dashboardEnseignant,
          UserRole.scolarite  => AppRoutes.dashboardScolarite,
        };
      }

      return null;
    },
    routes: [
      // ── Auth ──────────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.login,          builder: (_, __) => const LoginScreen()),
      GoRoute(path: AppRoutes.register,       builder: (_, __) => const RegisterScreen()),
      GoRoute(path: AppRoutes.forgotPassword, builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(path: AppRoutes.settings,       builder: (_, __) => const SettingsScreen()),
      GoRoute(path: AppRoutes.notifications,  builder: (_, __) => const NotificationsScreen()),

      // ── Étudiant ──────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.dashboardEtudiant, builder: (_, __) => const DashboardEtudiantScreen()),
      GoRoute(path: AppRoutes.matieres,          builder: (_, __) => const MatieresScreen()),
      GoRoute(path: AppRoutes.devoirs,           builder: (_, __) => const DevoirsScreen()),
      GoRoute(path: AppRoutes.notes,             builder: (_, __) => const NotesScreen()),
      GoRoute(path: AppRoutes.absences,          builder: (_, __) => const AbsencesScreen()),
      GoRoute(path: AppRoutes.edt,               builder: (_, __) => const EdtScreen()),
      GoRoute(path: AppRoutes.chatList,          builder: (_, __) => const ChatListScreen()),
      GoRoute(
        path: AppRoutes.chatRoom,
        builder: (_, state) => ChatRoomScreen(salleId: state.pathParameters['id']!),
      ),
      GoRoute(path: AppRoutes.bulletin,    builder: (_, __) => const BulletinScreen()),
      GoRoute(path: AppRoutes.prediction,  builder: (_, __) => const PredictionScreen()),
      GoRoute(path: AppRoutes.simulateur,  builder: (_, __) => const SimulateurScreen()),
      GoRoute(
        path: AppRoutes.rendu,
        builder: (_, state) => RenduScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.matiereDetail,
        builder: (_, state) => MatiereDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(path: AppRoutes.profil, builder: (_, __) => const ProfilScreen()),

      // ── Enseignant ────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.dashboardEnseignant, builder: (_, __) => const DashboardEnseignantScreen()),
      GoRoute(path: AppRoutes.creerCours,          builder: (_, __) => const CreerCoursScreen()),
      GoRoute(path: AppRoutes.creerDevoir,         builder: (_, __) => const CreerDevoirScreen()),
      GoRoute(
        path: AppRoutes.corrigerRendu,
        builder: (_, state) => CorrigerRenduScreen(renduId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.saisirNotes,
        builder: (_, state) => SaisirNotesScreen(matiereId: state.pathParameters['matiereId']!),
      ),
      GoRoute(
        path: AppRoutes.saisirAbsences,
        builder: (_, state) => SaisirAbsencesScreen(matiereId: state.pathParameters['matiereId']!),
      ),
      GoRoute(path: AppRoutes.edtEnseignant,    builder: (_, __) => const EdtEnseignantScreen()),
      GoRoute(path: AppRoutes.profilEnseignant, builder: (_, __) => const ProfilEnseignantScreen()),

      // ── Scolarité ─────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.dashboardScolarite, builder: (_, __) => const DashboardScolariteScreen()),
      GoRoute(path: AppRoutes.configCalcul,       builder: (_, __) => const ConfigCalculScreen()),
      GoRoute(path: AppRoutes.credits,            builder: (_, __) => const CreditsScreen()),
      GoRoute(path: AppRoutes.publierResultats,   builder: (_, __) => const PublierResultatsScreen()),
      GoRoute(path: AppRoutes.publierEdt,         builder: (_, __) => const PublierEdtScreen()),
      GoRoute(path: AppRoutes.profilScolarite,    builder: (_, __) => const ProfilScolariteScreen()),
    ],
  );
});

// Notifier pour déclencher le refresh du router quand l'auth change
class _AuthNotifier extends ChangeNotifier {
  _AuthNotifier(Ref ref) {
    ref.listen(currentUserProvider, (_, __) => notifyListeners());
  }
}
