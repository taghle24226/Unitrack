import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Affiché par la version web tant que Firebase n'y est pas configuré,
/// plutôt qu'une page blanche.
class ConfigurationManquante extends StatelessWidget {
  const ConfigurationManquante({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'UniTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        // Builder : le thème doit être lu sous MaterialApp, pas au-dessus.
        home: Builder(
            builder: (context) => Scaffold(
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off_rounded, size: 48),
                            const SizedBox(height: 16),
                            Text(
                                'UniTrack n\'est pas encore disponible sur le web',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface)),
                            const SizedBox(height: 8),
                            const Text(
                              'Utilisez l\'application Android ou iOS en attendant. '
                              'Administrateur : voir docs/WEB_SETUP.md.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )),
      );
}
