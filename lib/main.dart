import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/providers/settings_provider.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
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
