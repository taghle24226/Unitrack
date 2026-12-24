import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/promo.dart';
import '../../../services/auth_service.dart';
import '../providers/session_provider.dart';
import '../../../core/widgets/marque.dart';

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
                    onPressed: () => ref.invalidate(currentUserProvider),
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

/// Compte enseignant ou scolarité pas encore validé. L'écran se ferme seul dès
/// la validation : le profil est suivi en temps réel.
class CompteEnAttenteScreen extends ConsumerWidget {
  const CompteEnAttenteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: SafeArea(
          child: EtatVide(
            icone: Icons.hourglass_top_rounded,
            titre: t('Compte en attente de validation'),
            message: t(
                'La scolarité doit confirmer votre rôle avant de vous donner accès à l\'application. Cette page s\'actualisera toute seule.'),
            action: OutlinedButton.icon(
              onPressed: () => ref.read(authServiceProvider).logout(),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text(t('Se déconnecter')),
            ),
          ),
        ),
      );
}

/// Étudiant sans filière ni niveau (compte créé avec Google, ancien compte).
class CompleterProfilScreen extends ConsumerStatefulWidget {
  const CompleterProfilScreen({super.key});

  @override
  ConsumerState<CompleterProfilScreen> createState() =>
      _CompleterProfilScreenState();
}

class _CompleterProfilScreenState extends ConsumerState<CompleterProfilScreen>
    with SoumissionMixin {
  String _niveau = Promo.niveaux.first;
  String _filiere = Promo.filieresLicence.first;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Votre promotion'),
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: context.textPrimaryColor)),
                    const SizedBox(height: 6),
                    Text(t('Elle détermine vos matières, votre emploi du temps et vos devoirs.'),
                        style: TextStyle(
                            fontSize: 14, color: context.textSecondaryColor)),
                    const SizedBox(height: 24),
                    ChoixPromo(
                      niveau: _niveau,
                      filiere: _filiere,
                      onChange: (n, f) => setState(() {
                        _niveau = n;
                        _filiere = f;
                      }),
                    ),
                    const SizedBox(height: 24),
                    GradientButton(
                      label: t('Continuer'),
                      chargement: envoi,
                      onPressed: () {
                        final uid =
                            ref.read(currentUserProvider).valueOrNull?.uid;
                        if (uid == null) return;
                        soumettre(
                          () => ref
                              .read(repositoryProvider)
                              .completerPromo(uid, _filiere, _niveau),
                          succes: t('Profil complété'),
                        );
                      },
                    ),
                    Center(
                      child: TextButton(
                        onPressed: () => ref.read(authServiceProvider).logout(),
                        child: Text(t('Se déconnecter')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
