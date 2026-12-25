import 'package:go_router/go_router.dart';

import '../../features/public/candidature_screen.dart';
import '../../features/public/offres_public_screen.dart';
import '../../features/public/suivi_screen.dart';
import '../constants/app_routes.dart';

final routesPubliques = <RouteBase>[
  GoRoute(
      path: AppRoutes.offres, builder: (_, __) => const OffresPublicScreen()),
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
];
