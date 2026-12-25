import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/providers/session_provider.dart';
import 'constants/app_routes.dart';
import 'l10n/langue.dart';
import 'widgets/responsive_scaffold.dart';
import 'widgets/ui.dart';

import 'router/routes_communes.dart';
import 'router/routes_publiques.dart';
import 'router/routes_console.dart';
import 'router/routes_etudiant.dart';
import 'router/routes_enseignant.dart';
import 'router/routes_scolarite.dart';
import 'router/acces.dart';

export 'router/acces.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ValueNotifier(0);
  ref.listen(currentUserProvider, (_, __) => notifier.value++);
  ref.onDispose(notifier.dispose);

  final router = GoRouter(
    observers: [ref.watch(suiviEcransProvider)],
    initialLocation: AppRoutes.splash,
    refreshListenable: notifier,
    redirect: (_, state) => redirection(
        ref.read(currentUserProvider), state.matchedLocation,
        suite: state.uri.queryParameters['suite'],
        adresse: state.uri.toString()),
    errorBuilder: (_, __) => const PageIntrouvable(),
    routes: [
      ...routesCommunes,
      ...routesPubliques,
      ...routesConsole,
      ...routesEtudiant,
      ...routesEnseignant,
      ...routesScolarite,
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class PageIntrouvable extends StatelessWidget {
  const PageIntrouvable({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: EtatVide(
          icone: Icons.link_off_rounded,
          titre: t('Page introuvable'),
          action: OutlinedButton(
            onPressed: () => context.go(AppRoutes.splash),
            child: Text(t('Retour à l\'accueil')),
          ),
        ),
      );
}
