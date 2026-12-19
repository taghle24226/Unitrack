import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../providers/notification_provider.dart';
import 'responsive_scaffold.dart';
import 'ui.dart';

const gradientTeal = LinearGradient(
  colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const gradientViolet = LinearGradient(
  colors: [Color(0xFF7C5CBF), Color(0xFF9B59B6)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const gradientScolarite = LinearGradient(
  colors: [Color(0xFF7C5CBF), Color(0xFF4F6EF7)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const gradientRouge = LinearGradient(
  colors: [Color(0xFFFF4757), Color(0xFFFF6B81)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const gradientVert = LinearGradient(
  colors: [Color(0xFF26DE81), Color(0xFF20BF6B)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Demande confirmation puis ferme la session. Le routeur ramène seul à
/// l'écran de connexion.
Future<void> seDeconnecter(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authServiceProvider);
  if (await confirmer(
    context,
    titre: 'Déconnexion',
    message: 'Voulez-vous vraiment vous déconnecter ?',
    action: 'Se déconnecter',
    danger: true,
  )) {
    await auth.logout();
  }
}

/// Une action du tableau de bord.
class ActionAccueil {
  final IconData icone;
  final String label;
  final String description;
  final LinearGradient gradient;
  final String route;

  const ActionAccueil(
      this.icone, this.label, this.description, this.gradient, this.route);
}

/// Structure commune aux tableaux de bord des trois rôles : bandeau et grille
/// sur téléphone, barre latérale sur tablette.
class TableauDeBord extends ConsumerWidget {
  final String espace;
  final String badge;
  final LinearGradient gradient;
  final String titreActions;
  final String Function(UserModel) salutation;
  final String Function(UserModel) sousTitre;
  final List<ActionAccueil> actions;
  final String routeProfil;
  final String labelAccueil;
  final String labelProfil;

  /// Contenu affiché au-dessus de la grille.
  final Widget? entete;
  final Widget? navigationBasse;

  const TableauDeBord({
    super.key,
    required this.espace,
    required this.badge,
    required this.gradient,
    required this.titreActions,
    required this.salutation,
    required this.sousTitre,
    required this.actions,
    required this.routeProfil,
    this.labelAccueil = 'Accueil',
    this.labelProfil = 'Mon profil',
    this.entete,
    this.navigationBasse,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final utilisateur = ref.watch(currentUserProvider);
    final nonLues = ref.watch(unreadCountProvider);
    final large = isWide(context);
    final marge = large ? 24.0 : 16.0;
    final echelle = MediaQuery.textScalerOf(context).scale(14) / 14;

    final contenu = VueAsync(
      valeur: utilisateur,
      reessayer: () => ref.invalidate(currentUserProvider),
      contenu: (user) {
        // Bref instant entre la fermeture de session et la redirection.
        if (user == null) return const SizedBox.shrink();
        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: large
                    ? _EnteteLarge(
                        titre: salutation(user),
                        sousTitre: sousTitre(user),
                        nonLues: nonLues,
                      )
                    : _Bandeau(
                        badge: badge,
                        gradient: gradient,
                        titre: salutation(user),
                        sousTitre: sousTitre(user),
                        nonLues: nonLues,
                        onProfil: navigationBasse == null
                            ? () => context.ouvrir(routeProfil)
                            : null,
                        onDeconnexion: () => seDeconnecter(context, ref),
                      ),
              ),
              if (entete != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(marge, 0, marge, 8),
                    child: entete,
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(marge, 12, marge, 10),
                  child: TitreSection(titreActions, gradient: gradient),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: marge),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 260,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    // La hauteur suit la taille de texte choisie par l'utilisateur.
                    mainAxisExtent: 76 + 40 * echelle,
                  ),
                  itemCount: actions.length,
                  itemBuilder: (_, i) => _CarteAction(actions[i]),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        );
      },
    );

    return Scaffold(
      backgroundColor: context.bgColor,
      bottomNavigationBar: large ? null : navigationBasse,
      body: !large
          ? contenu
          : Row(
              children: [
                AppSidebar(
                  items: [
                    NavItem(
                        icon: Icons.home_rounded,
                        label: labelAccueil,
                        route: '',
                        selected: true),
                    for (final a in actions)
                      NavItem(icon: a.icone, label: a.label, route: a.route),
                    const NavItem(
                        icon: Icons.notifications_rounded,
                        label: 'Notifications',
                        route: AppRoutes.notifications),
                    NavItem(
                        icon: Icons.person_rounded,
                        label: labelProfil,
                        route: routeProfil),
                  ],
                  headerGradient: gradient,
                  roleName: espace,
                  userName: utilisateur.valueOrNull?.prenom ?? '',
                  onLogout: () => seDeconnecter(context, ref),
                ),
                Expanded(child: contenu),
              ],
            ),
    );
  }
}

class _Bandeau extends StatelessWidget {
  final String badge, titre, sousTitre;
  final LinearGradient gradient;
  final int nonLues;
  final VoidCallback? onProfil;
  final VoidCallback onDeconnexion;

  const _Bandeau({
    required this.badge,
    required this.titre,
    required this.sousTitre,
    required this.gradient,
    required this.nonLues,
    required this.onProfil,
    required this.onDeconnexion,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        padding: const EdgeInsets.fromLTRB(20, 14, 14, 20),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: gradient.colors.first.withAlpha(60),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(30),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.school_rounded,
                              color: Colors.white, size: 14),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(badge,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                BoutonEntete(
                  icone: Icons.notifications_rounded,
                  infobulle: 'Notifications',
                  compteur: nonLues,
                  onPressed: () => context.ouvrir(AppRoutes.notifications),
                ),
                if (onProfil != null)
                  BoutonEntete(
                    icone: Icons.person_rounded,
                    infobulle: 'Mon profil',
                    onPressed: onProfil!,
                  ),
                BoutonEntete(
                  icone: Icons.logout_rounded,
                  infobulle: 'Se déconnecter',
                  onPressed: onDeconnexion,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(titre,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5)),
            const SizedBox(height: 4),
            Text(sousTitre,
                style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withAlpha(225),
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );
}

class _EnteteLarge extends StatelessWidget {
  final String titre, sousTitre;
  final int nonLues;

  const _EnteteLarge(
      {required this.titre, required this.sousTitre, required this.nonLues});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre,
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                          letterSpacing: -0.5)),
                  const SizedBox(height: 4),
                  Text(sousTitre,
                      style: TextStyle(
                          fontSize: 14, color: context.textSecondaryColor)),
                ],
              ),
            ),
            BoutonEntete(
              icone: Icons.notifications_rounded,
              infobulle: 'Notifications',
              compteur: nonLues,
              surDegrade: false,
              onPressed: () => context.ouvrir(AppRoutes.notifications),
            ),
          ],
        ),
      );
}

/// Bouton d'en-tête de 48 × 48 points, avec pastille facultative.
class BoutonEntete extends StatelessWidget {
  final IconData icone;
  final String infobulle;
  final int compteur;
  final bool surDegrade;
  final VoidCallback onPressed;

  const BoutonEntete({
    super.key,
    required this.icone,
    required this.infobulle,
    required this.onPressed,
    this.compteur = 0,
    this.surDegrade = true,
  });

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: compteur > 0 ? '$infobulle ($compteur non lues)' : infobulle,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: Badge(
          isLabelVisible: compteur > 0,
          label: Text(compteur > 99 ? '99+' : '$compteur'),
          backgroundColor: AppColors.dangerFonce,
          textColor: Colors.white,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: surDegrade
                  ? Colors.white.withAlpha(35)
                  : context.surfaceColor,
              borderRadius: BorderRadius.circular(10),
              border:
                  surDegrade ? null : Border.all(color: context.borderColor),
            ),
            child: Icon(icone,
                color: surDegrade ? Colors.white : context.textPrimaryColor,
                size: 18),
          ),
        ),
      );
}

class _CarteAction extends StatelessWidget {
  final ActionAccueil action;
  const _CarteAction(this.action);

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.all(14),
        bordure: action.gradient.colors.first.withAlpha(60),
        onTap: () => context.ouvrir(action.route),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: action.gradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(action.icone, color: Colors.white, size: 18),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor)),
                Text(action.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11, color: context.textSecondaryColor)),
              ],
            ),
          ],
        ),
      );
}

/// Chiffre clé.
class CarteChiffre extends StatelessWidget {
  final String label, valeur;
  final IconData icone;
  final LinearGradient gradient;

  const CarteChiffre({
    super.key,
    required this.label,
    required this.valeur,
    required this.icone,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icone, color: Colors.white, size: 14),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(valeur,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                      letterSpacing: -0.5)),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11,
                    color: context.textSecondaryColor,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );
}

String salutationDuMoment(String prenom) {
  final h = DateTime.now().hour;
  return '${h >= 18 || h < 6 ? 'Bonsoir' : 'Bonjour'}, $prenom !';
}
