import 'package:go_router/go_router.dart';

import '../../features/plateforme/assistance_console_screen.dart';
import '../../features/plateforme/clients_screen.dart';
import '../../features/plateforme/facturation_screen.dart';
import '../../features/plateforme/offres_screen.dart';
import '../../features/plateforme/parametres_console_screen.dart';
import '../../features/plateforme/reseau_console_screen.dart';
import '../../features/plateforme/vue_generale_screen.dart';
import '../constants/app_routes.dart';

final routesConsole = <RouteBase>[
  GoRoute(
      path: AppRoutes.console, builder: (_, __) => const VueGeneraleScreen()),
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
      builder: (_, state) => DemandeScreen(id: state.pathParameters['id']!)),
  GoRoute(
      path: AppRoutes.consoleFacturation,
      builder: (_, state) =>
          FacturationScreen(vue: state.uri.queryParameters['vue'])),
  GoRoute(
      path: AppRoutes.consoleFacture,
      builder: (_, state) => FactureScreen(id: state.pathParameters['id']!)),
  GoRoute(
      path: AppRoutes.consoleAssistance,
      builder: (_, __) => const AssistanceConsoleScreen()),
  GoRoute(
      path: AppRoutes.consoleTicket,
      builder: (_, state) => TicketConsoleScreen(
          inst: state.pathParameters['inst']!,
          id: state.pathParameters['id']!)),
  GoRoute(
      path: AppRoutes.consoleReseau,
      builder: (_, __) => const ReseauConsoleScreen()),
  GoRoute(
      path: AppRoutes.consoleParametres,
      builder: (_, state) =>
          ParametresConsoleScreen(vue: state.uri.queryParameters['vue'])),
];
