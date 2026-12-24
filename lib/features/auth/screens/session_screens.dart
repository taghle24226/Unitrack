import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/widgets/marque.dart';
import '../../../core/widgets/ui.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';

/// Affiché le temps de retrouver la session. Évite de montrer l'écran de
/// connexion à un utilisateur déjà connecté.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  late final Timer _minuteur;
  bool _tropLong = false;

  @override
  void initState() {
    super.initState();
    _minuteur = Timer(
        const Duration(seconds: 12), () => setState(() => _tropLong = true));
  }

  @override
  void dispose() {
    _minuteur.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(currentUserProvider);
    final erreur = session.hasError
        ? messageErreur(session.error!)
        : _tropLong
            ? t('Le serveur ne répond pas. Vérifiez votre connexion.')
            : null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                const LogoUniTrack(),
                const SizedBox(height: 40),
                if (erreur == null)
                  CircularProgressIndicator(semanticsLabel: t('Chargement'))
                else ...[
                  BandeauErreur(erreur),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => relireSession(ref),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(t('Réessayer')),
                  ),
                  TextButton(
                    onPressed: () => ref.read(authServiceProvider).logout(),
                    child: Text(t('Se déconnecter')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Étudiant inscrit sans formation active : l'établissement doit compléter son
/// inscription. L'écran se ferme seul dès que c'est fait.
class SansPromotionScreen extends ConsumerWidget {
  const SansPromotionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: SafeArea(
          child: EtatVide(
            icone: Icons.school_outlined,
            titre: t('Votre promotion n\'est pas encore fixée'),
            message: t(
                'La scolarité de votre établissement doit compléter votre inscription. Cette page s\'actualisera toute seule.'),
            action: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.go(AppRoutes.etablissements),
                  icon: const Icon(Icons.apartment_rounded, size: 18),
                  label: Text(t('Mes établissements')),
                ),
                TextButton(
                  onPressed: () => ref.read(authServiceProvider).logout(),
                  child: Text(t('Se déconnecter')),
                ),
              ],
            ),
          ),
        ),
      );
}
