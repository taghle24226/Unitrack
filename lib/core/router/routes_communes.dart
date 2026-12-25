import 'package:go_router/go_router.dart';

import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/session_screens.dart';
import '../../features/etablissements/etablissements_screen.dart';
import '../../features/etablissements/rejoindre_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/public/invitation_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../constants/app_routes.dart';

final routesCommunes = <RouteBase>[
  GoRoute(path: AppRoutes.splash, builder: (_, __) => const SplashScreen()),
  GoRoute(
      path: AppRoutes.login,
      builder: (_, state) =>
          LoginScreen(suite: state.uri.queryParameters['suite'])),
  GoRoute(path: AppRoutes.register, builder: (_, __) => const RegisterScreen()),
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
  GoRoute(path: AppRoutes.settings, builder: (_, __) => const SettingsScreen()),
  GoRoute(
      path: AppRoutes.notifications,
      builder: (_, __) => const NotificationsScreen()),
];
