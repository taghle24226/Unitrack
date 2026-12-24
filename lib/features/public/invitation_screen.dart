import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/libelles.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../models/user_model.dart';
import '../auth/providers/session_provider.dart';

final _invitationProvider = FutureProvider.autoDispose.family<Fiche, String>(
    (ref, jeton) async => Fiche.reponse(await ref
        .watch(backendProvider)
        .appeler('public.invitation', {'jeton': jeton})));

/// Lien reçu par un membre invité. Il n'ouvre l'accès qu'au compte dont
/// l'adresse a été invitée.
class InvitationScreen extends ConsumerStatefulWidget {
  final String jeton;
  const InvitationScreen({super.key, required this.jeton});

  @override
  ConsumerState<InvitationScreen> createState() => _InvitationScreenState();
}

class _InvitationScreenState extends ConsumerState<InvitationScreen>
    with SoumissionMixin {
  Future<void> _accepter(UserModel user) async {
    Map<String, dynamic>? r;
    final ok = await soumettre(() async {
      r = await appelerServeur(
          context, ref, 'adhesion.accepter', {'jeton': widget.jeton});
    }, succes: t('Bienvenue !'), enLigne: true);
    if (!ok || !mounted) return;
    final fiche = Fiche.reponse(r);
    final routeur = GoRouter.of(context);
    // Le routeur quitte cette page dès que l'établissement est ouvert.
    await ref.read(contexteProvider.notifier).ouvrir(
        user.uid,
        fiche.texte('institutionId'),
        UserModel.espacesDe(fiche.textes('roles')).first);
    routeur.go(AppRoutes.splash);
  }

  String _avecSuite(String route) => Uri(
      path: route,
      queryParameters: {'suite': '/invitation/${widget.jeton}'}).toString();

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
        title: Text(t('Invitation')),
      ),
      body: VueAsync(
        valeur: ref.watch(_invitationProvider(widget.jeton)),
        reessayer: () => ref.invalidate(_invitationProvider(widget.jeton)),
        contenu: (i) {
          final memeAdresse =
              user?.email.toLowerCase() == i.texte('email').toLowerCase();
          return ListView(
            padding: margesPage(context, haut: 12),
            children: [
              CarteInfos(titre: i.texte('etablissement'), lignes: [
                (t('Votre rôle'), libellesRoles(i.textes('roles'))),
                (t('Adresse invitée'), i.texte('email')),
              ]),
              const SizedBox(height: 16),
              if (user == null) ...[
                BandeauInfo(t(
                    'Connectez-vous ou créez un compte avec l\'adresse invitée.')),
                const SizedBox(height: 16),
                GradientButton(
                    label: t('Se connecter'),
                    onPressed: () => context.go(_avecSuite(AppRoutes.login))),
                const SizedBox(height: 8),
                OutlinedButton(
                    onPressed: () => context.go(_avecSuite(AppRoutes.register)),
                    child: Text(t('Créer un compte'))),
              ] else if (memeAdresse)
                GradientButton(
                    label: t('Accepter l\'invitation'),
                    chargement: envoi,
                    onPressed: () => _accepter(user))
              else ...[
                BandeauErreur(t(
                    'Vous êtes connecté avec {email}. Cette invitation est destinée à une autre adresse.',
                    {'email': user.email})),
                const SizedBox(height: 16),
                OutlinedButton(
                    onPressed: () => ref.read(authServiceProvider).logout(),
                    child: Text(t('Changer de compte'))),
              ],
            ],
          );
        },
      ),
    );
  }
}
