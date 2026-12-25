import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/etablissement_model.dart';
import '../../models/promo.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../providers/navigation_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/recherche_provider.dart';
import '../router.dart';
import '../theme/app_theme.dart';
import '../utils/libelles.dart';
import 'dashboard_widgets.dart';
import 'logo.dart';
import 'marque.dart';
import 'ui.dart';
import 'verre.dart';
import 'navigation/destinations.dart';

export 'navigation/destinations.dart';

part 'navigation/barre_flottante.dart';
part 'navigation/panneau_lateral.dart';
part 'navigation/suivi_ecrans.dart';

/// Téléphone : barre flottante. Tablette : rail. Grand écran : panneau latéral.
enum FormatEcran {
  telephone,
  tablette,
  large;

  static FormatEcran de(BuildContext context) =>
      switch (MediaQuery.sizeOf(context).width) {
        < 600 => telephone,
        < 1100 => tablette,
        _ => large,
      };
}

/// Navigation permanente autour des écrans de l'espace connecté.
class CadreNavigation extends ConsumerWidget {
  final Widget child;
  const CadreNavigation({super.key, required this.child});

  /// Hauteur de la barre flottante, marge comprise.
  static const _hauteurBarre = 64.0;
  static const _margeBarre = 12.0;

  Future<void> _aller(WidgetRef ref, List<Destination> liste, String route,
      String chemin) async {
    if (chemin == route) return;
    final routeur = ref.read(routerProvider);
    final dessus = ref.read(suiviEcransProvider).dessus;
    if (dessus is ModalRoute &&
        dessus.popDisposition == RoutePopDisposition.doNotPop) {
      // Saisie non enregistrée : l'écran demande lui-même confirmation.
      await dessus.navigator?.maybePop();
      return;
    }
    final accueil = liste.first.route;
    if (route == accueil) return routeur.go(accueil);
    // Le retour ramène toujours à l'accueil, sans empiler les onglets.
    if (chemin == accueil || !routeur.canPop()) {
      routeur.push(route);
    } else {
      routeur.go(accueil);
      routeur.push(route);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final routeur = ref.watch(routerProvider);
    if (user == null) return child;
    final dansEspace = user.institutionId.isNotEmpty &&
        (user.role != UserRole.etudiant || Promo.de(user) != null);
    if (!dansEspace && user.plateforme.isEmpty) return child;
    final reduite = ref.watch(navigationReduiteProvider);
    final etab = ref.watch(etablissementProvider).valueOrNull;
    final assistant =
        ref.watch(experimentalProvider.select((e) => e.assistant));
    final suivi = ref.watch(suiviEcransProvider);
    return ListenableBuilder(
      listenable:
          Listenable.merge([ref.watch(_pageCouranteProvider), suivi.panneaux]),
      builder: (context, _) {
        final config = routeur.routerDelegate.currentConfiguration;
        final chemin = config.isEmpty ? '' : config.last.matchedLocation;
        final console = chemin == AppRoutes.console ||
            chemin.startsWith('${AppRoutes.console}/');
        // Choix de l'établissement, invitation, demande d'offre : pages sans
        // espace, donc sans sa navigation.
        if (console ? user.plateforme.isEmpty : !dansEspace || _seule(chemin)) {
          return child;
        }
        final liste = console
            ? destinationsConsole(user)
            : destinationsDe(user,
                assistant: assistant, frais: etab?.fraisActifs ?? false);
        final communes = destinationsCommunes(console: console);
        final active = destinationActive([...liste, ...communes], chemin);
        void aller(String route) => _aller(ref, liste, route, chemin);
        final contenu = console || etab == null
            ? child
            : _SelonAcces(etab: etab, user: user, chemin: chemin, child: child);
        final cadre = switch (FormatEcran.de(context)) {
          FormatEcran.telephone => _telephone(
              context, contenu, liste, chemin, suivi.panneaux.value > 0, aller),
          FormatEcran.large when !reduite => _cote(
              264,
              _PanneauLateral(
                  user: user,
                  console: console,
                  liste: liste,
                  communes: communes,
                  active: active,
                  aller: aller),
              _avecFil(liste, active, chemin, contenu, aller)),
          final format => _cote(
              88,
              _Rail(
                  liste: liste,
                  communes: communes,
                  active: active,
                  aller: aller,
                  deployer: format == FormatEcran.large),
              format == FormatEcran.large
                  ? _avecFil(liste, active, chemin, contenu, aller)
                  : contenu),
        };
        if (!console) return cadre;
        final theme = Theme.of(context);
        return Theme(
          data: AppTheme.theme(theme.brightness,
              accent: AccentRole.ardoise,
              contraste: MediaQuery.highContrastOf(context)),
          child: cadre,
        );
      },
    );
  }

  static bool _seule(String chemin) =>
      chemin == AppRoutes.etablissements ||
      chemin == AppRoutes.rejoindre ||
      chemin == AppRoutes.splash ||
      chemin.startsWith('/invitation') ||
      chemin.startsWith('/offres') ||
      chemin == AppRoutes.candidature ||
      chemin == AppRoutes.verifier;

  Widget _cote(double largeur, Widget navigation, Widget contenu) =>
      Row(children: [
        navigation,
        // Le bord intérieur n'a plus d'encoche.
        Expanded(
          child: Builder(
            builder: (context) => MediaQuery.removePadding(
              context: context,
              removeLeft: Directionality.of(context) == TextDirection.ltr,
              removeRight: Directionality.of(context) == TextDirection.rtl,
              child: LargeurNavigation(largeur: largeur, child: contenu),
            ),
          ),
        ),
      ]);

  /// Fil d'Ariane, seulement sur une page ouverte depuis une autre.
  Widget _avecFil(List<Destination> liste, String? active, String chemin,
      Widget contenu, void Function(String) aller) {
    final parent = liste.where((d) => d.route == active).firstOrNull;
    final detail = parent != null &&
        parent.route != chemin &&
        parent.route != liste.first.route;
    return Column(children: [
      if (detail)
        _FilAriane(accueil: liste.first, parent: parent, aller: aller),
      Expanded(child: contenu),
    ]);
  }

  Widget _telephone(
      BuildContext context,
      Widget contenu,
      List<Destination> liste,
      String chemin,
      bool panneau,
      void Function(String) aller) {
    final onglets = liste.where((d) => d.principale).toList();
    final clavier = MediaQuery.viewInsetsOf(context).bottom > 0;
    final surOnglet = onglets.any((d) => d.route == chemin);
    final visible = surOnglet && !clavier && !panneau;
    final media = MediaQuery.of(context);
    final bas = media.padding.bottom > _margeBarre
        ? media.padding.bottom - 8
        : _margeBarre;
    final reserve = bas + _hauteurBarre + _margeBarre;
    return Stack(children: [
      MediaQuery(
        // Les pages réservent d'elles-mêmes la place de la barre.
        data: !surOnglet || clavier
            ? media
            : media.copyWith(
                padding: media.padding.copyWith(bottom: reserve),
                // Le bouton flottant et les messages suivent cette marge-ci.
                viewPadding: media.viewPadding.copyWith(bottom: reserve),
              ),
        child: contenu,
      ),
      PositionedDirectional(
        start: 16,
        end: 16,
        bottom: bas,
        child: IgnorePointer(
          ignoring: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: AnimatedSlide(
              duration: dureeAnimation(context),
              curve: Curves.easeOutCubic,
              offset: visible ? Offset.zero : const Offset(0, 0.4),
              child: AnimatedOpacity(
                duration: dureeAnimation(context, 180),
                opacity: visible ? 1 : 0,
                child: BarreFlottante(
                    onglets: onglets, chemin: chemin, aller: aller),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
