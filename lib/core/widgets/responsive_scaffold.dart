import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/promo.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../l10n/langue.dart';
import '../providers/notification_provider.dart';
import '../providers/recherche_provider.dart';
import '../router.dart';
import 'dashboard_widgets.dart';
import 'marque.dart';
import 'verre.dart';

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

class Destination {
  final IconData icone;
  final String label;
  final String route;

  /// Présente dans la barre du téléphone. Les autres y sont accessibles depuis
  /// les raccourcis de l'accueil et le profil.
  final bool principale;

  /// Libellé de la barre du téléphone, où la place manque.
  final String? court;

  const Destination(this.icone, this.label, this.route,
      {this.principale = false, this.court});
}

/// Destinations d'un espace. L'[assistant] disparaît s'il est désactivé dans les
/// paramètres.
List<Destination> destinationsDe(UserRole role, {bool assistant = true}) =>
    switch (role) {
      UserRole.etudiant => [
          Destination(
              Icons.home_rounded, t('Accueil'), AppRoutes.dashboardEtudiant,
              principale: true),
          Destination(
              Icons.today_rounded, t('Aujourd\'hui'), AppRoutes.aujourdhui),
          Destination(
              Icons.menu_book_rounded, t('Mes matières'), AppRoutes.matieres,
              principale: true, court: t('Matières')),
          Destination(
              Icons.assignment_rounded, t('Mes devoirs'), AppRoutes.devoirs,
              principale: true, court: t('Devoirs')),
          Destination(Icons.grade_rounded, t('Mes notes'), AppRoutes.notes,
              principale: true, court: t('Notes')),
          Destination(Icons.calendar_month_rounded, t('Emploi du temps'),
              AppRoutes.edt),
          Destination(
              Icons.forum_rounded, t('Discussions'), AppRoutes.chatList),
          Destination(
              Icons.event_busy_rounded, t('Mes absences'), AppRoutes.absences),
          Destination(Icons.workspace_premium_rounded, t('Bulletin'),
              AppRoutes.bulletin),
          Destination(Icons.flag_rounded, t('Objectifs et simulation'),
              AppRoutes.prediction),
          Destination(
              Icons.search_rounded, t('Recherche'), AppRoutes.recherche),
          if (assistant)
            Destination(Icons.auto_stories_rounded, t('Assistant de révision'),
                AppRoutes.assistant),
          Destination(Icons.person_rounded, t('Profil'), AppRoutes.profil,
              principale: true),
        ],
      UserRole.enseignant => [
          Destination(
              Icons.home_rounded, t('Accueil'), AppRoutes.dashboardEnseignant,
              principale: true),
          Destination(Icons.calendar_month_rounded, t('Mon planning'),
              AppRoutes.edtEnseignant,
              principale: true, court: t('Planning')),
          Destination(Icons.menu_book_rounded, t('Mes cours'),
              AppRoutes.coursEnseignant,
              principale: true, court: t('Cours')),
          Destination(Icons.rate_review_rounded, t('Rendus'), AppRoutes.rendus,
              principale: true),
          Destination(Icons.edit_note_rounded, t('Saisir les notes'),
              AppRoutes.notesEnseignant),
          Destination(Icons.how_to_reg_rounded, t('Absences'),
              AppRoutes.absencesEnseignant),
          Destination(Icons.search_rounded, t('Recherche'),
              AppRoutes.rechercheEnseignant),
          Destination(
              Icons.person_rounded, t('Profil'), AppRoutes.profilEnseignant,
              principale: true),
        ],
      UserRole.scolarite => [
          Destination(
              Icons.home_rounded, t('Accueil'), AppRoutes.dashboardScolarite,
              principale: true),
          Destination(
              Icons.people_alt_rounded, t('Comptes'), AppRoutes.utilisateurs,
              principale: true),
          Destination(Icons.calendar_view_week_rounded, t('Plannings'),
              AppRoutes.publierEdt,
              principale: true),
          Destination(Icons.workspace_premium_rounded, t('Résultats'),
              AppRoutes.publierResultats,
              principale: true),
          Destination(
              Icons.stars_rounded, t('Modules et crédits'), AppRoutes.credits),
          Destination(
              Icons.tune_rounded, t('Barème et poids'), AppRoutes.configCalcul),
          Destination(Icons.analytics_rounded, t('Statistiques'),
              AppRoutes.statistiques),
          Destination(
              Icons.person_rounded, t('Profil'), AppRoutes.profilScolarite,
              principale: true),
        ],
    };

/// Destination affichée : la plus précise dont l'adresse contient [chemin].
String? destinationActive(List<Destination> liste, String chemin) {
  final candidates = [
    for (final d in liste)
      if (chemin == d.route || chemin.startsWith('${d.route}/')) d.route,
  ]..sort((a, b) => b.length.compareTo(a.length));
  return candidates.firstOrNull;
}

/// Écran du dessus, pour masquer la barre sous un panneau et ne pas perdre une
/// saisie en changeant de page.
class SuiviEcrans extends NavigatorObserver {
  final panneaux = ValueNotifier(0);
  final _pile = <Route<dynamic>>[];

  Route<dynamic>? get dessus => _pile.lastOrNull;

  void _changer(Route<dynamic>? retiree, Route<dynamic>? ajoutee) {
    _pile.remove(retiree);
    if (ajoutee != null) _pile.add(ajoutee);
    final n = _pile.whereType<PopupRoute<dynamic>>().length;
    // L'observateur est parfois appelé pendant la construction.
    WidgetsBinding.instance.addPostFrameCallback((_) => panneaux.value = n);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? precedente) =>
      _changer(null, route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? precedente) =>
      _changer(route, null);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? precedente) =>
      _changer(route, null);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _changer(oldRoute, newRoute);
}

final suiviEcransProvider = Provider((_) => SuiviEcrans());

/// Prévient d'un changement de page, jamais pendant une construction : un
/// changement de langue recrée le routeur au milieu d'une image.
class _PageCourante extends ChangeNotifier {
  final Listenable _source;
  bool _ferme = false;
  _PageCourante(this._source) {
    _source.addListener(_prevenir);
  }

  void _prevenir() {
    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      return notifyListeners();
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_ferme) notifyListeners();
    });
  }

  @override
  void dispose() {
    _ferme = true;
    _source.removeListener(_prevenir);
    super.dispose();
  }
}

final _pageCouranteProvider = Provider((ref) {
  final page = _PageCourante(ref.watch(routerProvider).routerDelegate);
  ref.onDispose(page.dispose);
  return page;
});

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
    final pret = user != null &&
        user.compteValide &&
        (user.role != UserRole.etudiant || Promo.de(user) != null);
    if (!pret) return child;
    final suivi = ref.watch(suiviEcransProvider);
    return ListenableBuilder(
      listenable:
          Listenable.merge([ref.watch(_pageCouranteProvider), suivi.panneaux]),
      builder: (context, _) {
        final config = routeur.routerDelegate.currentConfiguration;
        final chemin = config.isEmpty ? '' : config.last.matchedLocation;
        final liste = destinationsDe(user.role,
            assistant:
                ref.watch(experimentalProvider.select((e) => e.assistant)));
        final active = destinationActive([...liste, ..._communes()], chemin);
        void aller(String route) => _aller(ref, liste, route, chemin);
        return switch (FormatEcran.de(context)) {
          FormatEcran.telephone =>
            _telephone(context, liste, chemin, suivi.panneaux.value > 0, aller),
          FormatEcran.tablette =>
            _cote(_Rail(liste: liste, active: active, aller: aller), child),
          FormatEcran.large => _cote(
              _PanneauLateral(
                  user: user, liste: liste, active: active, aller: aller),
              child),
        };
      },
    );
  }

  Widget _cote(Widget navigation, Widget contenu) => Row(children: [
        navigation,
        // Le bord intérieur n'a plus d'encoche.
        Expanded(
          child: Builder(
            builder: (context) => MediaQuery.removePadding(
              context: context,
              removeLeft: Directionality.of(context) == TextDirection.ltr,
              removeRight: Directionality.of(context) == TextDirection.rtl,
              child: contenu,
            ),
          ),
        ),
      ]);

  Widget _telephone(BuildContext context, List<Destination> liste,
      String chemin, bool panneau, void Function(String) aller) {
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
        child: child,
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

class BarreFlottante extends StatelessWidget {
  final List<Destination> onglets;
  final String chemin;
  final void Function(String) aller;
  const BarreFlottante(
      {super.key,
      required this.onglets,
      required this.chemin,
      required this.aller});

  @override
  Widget build(BuildContext context) => Verre(
        ombre: true,
        densite: 0.74,
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            height: CadreNavigation._hauteurBarre,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(children: [
                for (final d in onglets)
                  Expanded(child: _onglet(context, d, d.route == chemin)),
              ]),
            ),
          ),
        ),
      );

  Widget _onglet(BuildContext context, Destination d, bool actif) {
    final couleur = actif ? context.accent : context.textSecondaryColor;
    return Semantics(
      selected: actif,
      button: true,
      label: d.label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => aller(d.route),
        child: AnimatedContainer(
          duration: dureeAnimation(context),
          decoration: BoxDecoration(
            color: context.accent
                .withAlpha(actif ? (context.isDark ? 46 : 28) : 0),
            borderRadius: BorderRadius.circular(18),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(d.icone, size: 22, color: couleur),
              const SizedBox(height: 2),
              // Texte agrandi : le libellé rétrécit pour tenir dans l'onglet.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(d.court ?? d.label,
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: actif ? FontWeight.w700 : FontWeight.w500,
                          color: couleur)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pages de tous les espaces, atteintes par l'en-tête et le profil sur
/// téléphone.
List<Destination> _communes() => [
      Destination(Icons.notifications_rounded, t('Notifications'),
          AppRoutes.notifications),
      Destination(Icons.settings_rounded, t('Paramètres'), AppRoutes.settings),
    ];

class _Rail extends ConsumerWidget {
  final List<Destination> liste;
  final String? active;
  final void Function(String) aller;
  const _Rail({required this.liste, required this.active, required this.aller});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _FondLateral(
        largeur: 88,
        child: Column(children: [
          const SizedBox(height: 12),
          const LogoUniTrack.compact(taille: 40),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final d in [...liste, ..._communes()])
                  _EntreeRail(d,
                      actif: d.route == active, onTap: () => aller(d.route)),
              ],
            ),
          ),
          IconButton(
            tooltip: t('Se déconnecter'),
            onPressed: () => seDeconnecterDepuisCadre(ref),
            icon: Icon(Icons.logout_rounded, color: context.textSecondaryColor),
          ),
          const SizedBox(height: 8),
        ]),
      );
}

class _EntreeRail extends StatelessWidget {
  final Destination d;
  final bool actif;
  final VoidCallback onTap;
  const _EntreeRail(this.d, {required this.actif, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final couleur = actif ? context.accent : context.textSecondaryColor;
    return Semantics(
      selected: actif,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            AnimatedContainer(
              duration: dureeAnimation(context),
              width: 52,
              height: 32,
              decoration: BoxDecoration(
                color: context.accent
                    .withAlpha(actif ? (context.isDark ? 46 : 28) : 0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(d.icone, size: 22, color: couleur),
            ),
            const SizedBox(height: 4),
            Text(d.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: actif ? FontWeight.w700 : FontWeight.w500,
                    color: couleur)),
          ]),
        ),
      ),
    );
  }
}

class _PanneauLateral extends ConsumerWidget {
  final UserModel user;
  final List<Destination> liste;
  final String? active;
  final void Function(String) aller;
  const _PanneauLateral(
      {required this.user,
      required this.liste,
      required this.active,
      required this.aller});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nonLues = ref.watch(unreadCountProvider);
    return _FondLateral(
      largeur: 264,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Row(children: [
              const LogoUniTrack.compact(taille: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('UniTrack',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: context.textPrimaryColor)),
                    Text(user.nomComplet,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12, color: context.textSecondaryColor)),
                  ],
                ),
              ),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final d in [
                  ...liste,
                  ..._communes(),
                ])
                  _EntreePanneau(
                    d,
                    actif: d.route == active,
                    compteur: d.route == AppRoutes.notifications ? nonLues : 0,
                    onTap: () => aller(d.route),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: _EntreePanneau(
              Destination(Icons.logout_rounded, t('Se déconnecter'), ''),
              actif: false,
              onTap: () => seDeconnecterDepuisCadre(ref),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntreePanneau extends StatelessWidget {
  final Destination d;
  final bool actif;
  final int compteur;
  final VoidCallback onTap;
  const _EntreePanneau(this.d,
      {required this.actif, required this.onTap, this.compteur = 0});

  @override
  Widget build(BuildContext context) {
    final couleur = actif ? context.accent : context.textPrimaryColor;
    return Semantics(
      selected: actif,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: dureeAnimation(context, 180),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: context.accent
                .withAlpha(actif ? (context.isDark ? 46 : 26) : 0),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            Icon(d.icone,
                size: 20,
                color: actif ? context.accent : context.textSecondaryColor),
            const SizedBox(width: 12),
            Expanded(
              child: Text(d.label,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: actif ? FontWeight.w700 : FontWeight.w500,
                      color: couleur)),
            ),
            if (compteur > 0)
              Badge(
                  label: Text(compteur > 99 ? '99+' : '$compteur'),
                  backgroundColor: AppColors.dangerFonce,
                  textColor: Colors.white),
          ]),
        ),
      ),
    );
  }
}

/// Surface latérale. Rien ne défile dessous : un flou n'y changerait rien.
class _FondLateral extends StatelessWidget {
  final double largeur;
  final Widget child;
  const _FondLateral({required this.largeur, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
              context.accentFond.withAlpha(context.isDark ? 16 : 7),
              context.surfaceColor),
          border:
              BorderDirectional(end: BorderSide(color: context.borderColor)),
        ),
        child: SafeArea(
          left: Directionality.of(context) == TextDirection.ltr,
          right: Directionality.of(context) == TextDirection.rtl,
          child: SizedBox(
            width: largeur,
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      );
}
