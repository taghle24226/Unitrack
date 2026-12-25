import 'package:go_router/go_router.dart';

import '../../features/assistant/assistant_screen.dart';
import '../../features/aujourdhui/aujourdhui_screen.dart';
import '../../features/classes/classe_screen.dart';
import '../../features/classes/classes_screen.dart';
import '../../features/etudiant/absences/absences_screen.dart';
import '../../features/etudiant/bulletin/bulletin_screen.dart';
import '../../features/etudiant/chat/chat_list_screen.dart';
import '../../features/etudiant/chat/chat_room_screen.dart';
import '../../features/etudiant/dashboard/dashboard_etudiant_screen.dart';
import '../../features/etudiant/demarches/demarches_screen.dart';
import '../../features/etudiant/devoirs/devoirs_screen.dart';
import '../../features/etudiant/devoirs/rendu_screen.dart';
import '../../features/etudiant/edt/edt_screen.dart';
import '../../features/etudiant/ia/prediction_screen.dart';
import '../../features/etudiant/ia/simulateur_screen.dart';
import '../../features/etudiant/matieres/matiere_detail_screen.dart';
import '../../features/etudiant/matieres/matieres_screen.dart';
import '../../features/etudiant/notes/notes_screen.dart';
import '../../features/etudiant/profil/profil_screen.dart';
import '../../features/recherche/recherche_screen.dart';
import '../constants/app_routes.dart';

final routesEtudiant = <RouteBase>[
  GoRoute(
      path: AppRoutes.dashboardEtudiant,
      builder: (_, __) => const DashboardEtudiantScreen()),
  GoRoute(
      path: AppRoutes.aujourdhui, builder: (_, __) => const AujourdhuiScreen()),
  GoRoute(
      path: AppRoutes.recherche, builder: (_, __) => const RechercheScreen()),
  GoRoute(
      path: AppRoutes.assistant,
      builder: (_, state) =>
          AssistantScreen(classeId: state.uri.queryParameters['classe'] ?? '')),
  GoRoute(path: AppRoutes.matieres, builder: (_, __) => const MatieresScreen()),
  GoRoute(path: AppRoutes.devoirs, builder: (_, __) => const DevoirsScreen()),
  GoRoute(path: AppRoutes.notes, builder: (_, __) => const NotesScreen()),
  GoRoute(path: AppRoutes.absences, builder: (_, __) => const AbsencesScreen()),
  GoRoute(path: AppRoutes.edt, builder: (_, __) => const EdtScreen()),
  GoRoute(path: AppRoutes.chatList, builder: (_, __) => const ChatListScreen()),
  GoRoute(
    path: AppRoutes.chatRoom,
    builder: (_, state) => ChatRoomScreen(salleId: state.pathParameters['id']!),
  ),
  GoRoute(path: AppRoutes.bulletin, builder: (_, __) => const BulletinScreen()),
  GoRoute(
      path: AppRoutes.prediction, builder: (_, __) => const PredictionScreen()),
  GoRoute(
      path: AppRoutes.simulateur, builder: (_, __) => const SimulateurScreen()),
  GoRoute(
    path: AppRoutes.rendu,
    builder: (_, state) => RenduScreen(id: state.pathParameters['id']!),
  ),
  GoRoute(
    path: AppRoutes.matiereDetail,
    builder: (_, state) => MatiereDetailScreen(id: state.pathParameters['id']!),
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
      path: AppRoutes.demarches, builder: (_, __) => const DemarchesScreen()),
];
