import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/providers/affichage_provider.dart';
import 'core/providers/navigation_provider.dart';
import 'core/providers/rappels_provider.dart';
import 'core/providers/recherche_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/router.dart';
import 'core/widgets/configuration_manquante.dart';
import 'features/auth/providers/session_provider.dart';

Future<void> main() async {
  // Adresses lisibles sur le web (/etudiant/notes au lieu de /#/etudiant/notes).
  usePathUrlStrategy();
  // Chaque écran ouvert a son adresse : un rechargement y ramène.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  WidgetsFlutterBinding.ensureInitialized();

  final options = AppConfig.optionsFirebase;
  if (options == null) return runApp(const ConfigurationManquante());
  await Firebase.initializeApp(options: options);
  if (AppConfig.emulateurs) await AppConfig.brancherEmulateurs();

  final container = ProviderContainer();
  await container.read(themeProvider.notifier).init();
  await container.read(localeProvider.notifier).init();
  await container.read(contexteProvider.notifier).init();
  await container.read(navigationReduiteProvider.notifier).init();
  await container.read(prefsNotifProvider.notifier).init();
  await container.read(prefsAffichageProvider.notifier).init();
  await container.read(rappelsActifsProvider.notifier).init();
  await container.read(experimentalProvider.notifier).init();
  await container
      .read(planificateurProvider)
      .initialiser((route) => container.read(routerProvider).push(route));

  runApp(UncontrolledProviderScope(
    container: container,
    child: const UniTrackApp(),
  ));
}
