import 'package:go_router/go_router.dart';

import '../../features/charge/presentation/mes_heures_screen.dart';
import '../../features/classes/classe_screen.dart';
import '../../features/classes/classes_screen.dart';
import '../../features/classes/qcm.dart';
import '../../features/enseignant/absences/saisir_absences_screen.dart';
import '../../features/enseignant/cours/cours_enseignant_screen.dart';
import '../../features/enseignant/cours/creer_cours_screen.dart';
import '../../features/enseignant/dashboard/dashboard_enseignant_screen.dart';
import '../../features/enseignant/devoirs/creer_devoir_screen.dart';
import '../../features/enseignant/edt/edt_enseignant_screen.dart';
import '../../features/enseignant/notes/saisir_notes_screen.dart';
import '../../features/enseignant/profil/profil_enseignant_screen.dart';
import '../../features/enseignant/rendus/corriger_rendu_screen.dart';
import '../../features/enseignant/rendus/rendus_screen.dart';
import '../../features/recherche/recherche_screen.dart';
import '../constants/app_routes.dart';
import 'routes_reseau.dart';

final routesEnseignant = <RouteBase>[
  ...routesOpportunites,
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
      path: AppRoutes.mesHeures, builder: (_, __) => const MesHeuresScreen()),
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
];
