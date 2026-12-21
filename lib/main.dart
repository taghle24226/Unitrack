import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/providers/settings_provider.dart';
import 'core/widgets/configuration_manquante.dart';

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
  await container.read(prefsNotifProvider.notifier).init();

  runApp(UncontrolledProviderScope(
    container: container,
    child: const UniTrackApp(),
  ));
}
