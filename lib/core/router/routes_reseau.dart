import 'package:go_router/go_router.dart';

import '../../features/recrutement/presentation/agenda_prive_screen.dart';
import '../../features/recrutement/presentation/cvs.dart';
import '../../features/recrutement/presentation/enseignants.dart';
import '../../features/recrutement/presentation/fil_screen.dart';
import '../../features/recrutement/presentation/missions.dart';
import '../../features/recrutement/presentation/offre_enseignant_screen.dart';
import '../../features/recrutement/presentation/offres_etablissement.dart';
import '../../features/recrutement/presentation/opportunites_screen.dart';
import '../../features/recrutement/presentation/profil_reseau_screen.dart';
import '../../features/recrutement/presentation/recrutement_screen.dart';
import '../../features/recrutement/presentation/releve_screen.dart';
import '../constants/app_routes.dart';

String _id(GoRouterState s) => s.pathParameters['id']!;

/// Pages communes aux deux côtés, sous la racine de chacun.
List<RouteBase> _communes(String racine) => [
      GoRoute(
          path: '$racine/fils/:id',
          builder: (_, s) => FilScreen(key: s.pageKey, id: _id(s))),
      GoRoute(
          path: '$racine/missions/:id',
          builder: (_, s) => MissionScreen(id: _id(s))),
      GoRoute(path: '$racine/heures', builder: (_, __) => const ReleveScreen()),
    ];

final routesOpportunites = <RouteBase>[
  GoRoute(
      path: AppRoutes.opportunites,
      builder: (_, s) => OpportunitesScreen(vue: s.uri.queryParameters['vue'])),
  GoRoute(
      path: '${AppRoutes.opportunites}/profil',
      builder: (_, __) => const ProfilReseauScreen()),
  GoRoute(
      path: '${AppRoutes.opportunites}/cv',
      builder: (_, __) => const CvsScreen()),
  GoRoute(
      path: '${AppRoutes.opportunites}/agenda',
      builder: (_, __) => const AgendaPriveScreen()),
  GoRoute(
      path: '${AppRoutes.opportunites}/offres/:id',
      builder: (_, s) => OffreEnseignantScreen(id: _id(s))),
  ..._communes(AppRoutes.opportunites),
];

final routesRecrutement = <RouteBase>[
  GoRoute(
      path: AppRoutes.recrutement,
      builder: (_, s) => RecrutementScreen(
          vue: s.uri.queryParameters['vue'],
          affecter: s.uri.queryParameters['affecter'])),
  GoRoute(
      path: '${AppRoutes.recrutement}/enseignants/:id',
      builder: (_, s) => EnseignantScreen(id: _id(s))),
  GoRoute(
      path: '${AppRoutes.recrutement}/offres/:id',
      builder: (_, s) => OffreEtablissementScreen(id: _id(s))),
  ..._communes(AppRoutes.recrutement),
];
