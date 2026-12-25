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

  /// Intertitre du panneau latéral, au-dessus de cette entrée.
  final String? groupe;

  const Destination(this.icone, this.label, this.route,
      {this.principale = false, this.court, this.groupe});
}

/// Destinations de l'espace ouvert. L'[assistant] disparaît s'il est désactivé
/// dans les paramètres, et [frais] si l'établissement ne les suit pas ici.
///
/// Dans l'administration, chacun ne voit que ce que ses droits ouvrent.
List<Destination> destinationsDe(UserModel user,
        {bool assistant = true, bool frais = false}) =>
    switch (user.role) {
      UserRole.etudiant => [
          Destination(
              Icons.home_rounded, t('Accueil'), AppRoutes.dashboardEtudiant,
              principale: true),
          Destination(
              Icons.today_rounded, t('Aujourd\'hui'), AppRoutes.aujourdhui),
          Destination(
              Icons.groups_rounded, t('Mes classes'), AppRoutes.classesEtudiant,
              principale: true, court: t('Classes')),
          Destination(
              Icons.menu_book_rounded, t('Mes matières'), AppRoutes.matieres),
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
          Destination(Icons.folder_shared_rounded, t('Mes démarches'),
              AppRoutes.demarches),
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
          Destination(Icons.groups_rounded, t('Mes classes'),
              AppRoutes.classesEnseignant,
              principale: true, court: t('Classes')),
          Destination(Icons.menu_book_rounded, t('Mes cours'),
              AppRoutes.coursEnseignant),
          Destination(Icons.rate_review_rounded, t('Rendus'), AppRoutes.rendus,
              principale: true),
          Destination(Icons.edit_note_rounded, t('Saisir les notes'),
              AppRoutes.notesEnseignant),
          Destination(Icons.how_to_reg_rounded, t('Absences'),
              AppRoutes.absencesEnseignant),
          Destination(
              Icons.timer_rounded, t('Mes heures'), AppRoutes.mesHeures),
          Destination(Icons.search_rounded, t('Recherche'),
              AppRoutes.rechercheEnseignant),
          Destination(
              Icons.person_rounded, t('Profil'), AppRoutes.profilEnseignant,
              principale: true),
        ],
      UserRole.scolarite => _administration(user, frais),
    };

/// La barre du téléphone montre l'accueil, le profil et les trois premières
/// pages ouvertes à la personne ; les autres sont dans les raccourcis.
List<Destination> _administration(UserModel user, bool frais) {
  final pages = [
    Destination(
        Icons.school_rounded, t('Étudiants'), AppRoutes.etudiantsScolarite,
        groupe: t('Scolarité')),
    Destination(
        Icons.how_to_reg_rounded, t('Candidatures'), AppRoutes.candidatures),
    Destination(Icons.workspace_premium_rounded, t('Résultats'),
        AppRoutes.publierResultats),
    Destination(Icons.description_rounded, t('Documents'), AppRoutes.documents),
    Destination(
        Icons.feedback_rounded, t('Réclamations'), AppRoutes.reclamations),
    Destination(
        Icons.calendar_view_week_rounded, t('Plannings'), AppRoutes.publierEdt,
        groupe: t('Pédagogie')),
    Destination(Icons.edit_calendar_rounded, t('Examens'), AppRoutes.examens),
    Destination(
        Icons.co_present_rounded, t('Charge des enseignants'), AppRoutes.charge,
        court: t('Charge')),
    Destination(
        Icons.stars_rounded, t('Modules et crédits'), AppRoutes.credits),
    Destination(Icons.groups_rounded, t('Classes'), AppRoutes.classesScolarite),
    Destination(
        Icons.tune_rounded, t('Barème et poids'), AppRoutes.configCalcul),
    if (frais)
      Destination(
          Icons.payments_rounded, t('Frais de scolarité'), AppRoutes.frais,
          groupe: t('Finances')),
    Destination(
        Icons.analytics_rounded, t('Statistiques'), AppRoutes.statistiques,
        groupe: t('Établissement')),
    Destination(
        Icons.people_alt_rounded, t('Équipe et accès'), AppRoutes.utilisateurs,
        court: t('Équipe')),
    Destination(Icons.account_tree_rounded, t('Campus et formations'),
        AppRoutes.structure),
    Destination(Icons.domain_rounded, t('Réglages'), AppRoutes.parametres),
    Destination(
        Icons.receipt_long_rounded, t('Abonnement'), AppRoutes.abonnement),
    Destination(
        Icons.support_agent_rounded, t('Assistance'), AppRoutes.assistance),
    Destination(Icons.download_rounded, t('Exporter'), AppRoutes.export),
  ];
  final ouvertes = <Destination>[];
  String? groupe, affiche;
  for (final d in pages) {
    groupe = d.groupe ?? groupe;
    if (!peutOuvrir(user, d.route)) continue;
    ouvertes.add(Destination(d.icone, d.label, d.route,
        court: d.court,
        principale: ouvertes.length < 3,
        groupe: groupe == affiche ? null : groupe));
    affiche = groupe;
  }
  return [
    Destination(Icons.home_rounded, t('Accueil'), AppRoutes.dashboardScolarite,
        principale: true),
    ...ouvertes,
    Destination(Icons.person_rounded, t('Profil'), AppRoutes.profilScolarite,
        principale: true),
  ];
}

/// Console du propriétaire : six groupes, distincts des établissements.
List<Destination> destinationsConsole(UserModel user) => [
      for (final d in _console())
        if (peutConsole(user, d.route)) d,
    ];

List<Destination> _console() => [
      Destination(
          Icons.space_dashboard_rounded, t('Vue générale'), AppRoutes.console,
          principale: true, court: t('Vue')),
      Destination(Icons.apartment_rounded, t('Établissements'),
          AppRoutes.consoleEtablissements,
          principale: true, court: t('Clients')),
      Destination(Icons.handshake_rounded, t('Offres et contrats'),
          AppRoutes.consoleOffres,
          principale: true, court: t('Offres')),
      Destination(Icons.receipt_long_rounded, t('Facturation'),
          AppRoutes.consoleFacturation,
          principale: true, court: t('Factures')),
      Destination(Icons.support_agent_rounded, t('Assistance'),
          AppRoutes.consoleAssistance,
          principale: true),
      Destination(Icons.policy_rounded, t('Paramètres et audit'),
          AppRoutes.consoleParametres),
    ];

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
        final communes = _communes(console: console);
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
List<Destination> _communes({required bool console}) => [
      if (console)
        Destination(Icons.swap_horiz_rounded, t('Mes établissements'),
            AppRoutes.etablissements)
      else
        Destination(Icons.notifications_rounded, t('Notifications'),
            AppRoutes.notifications),
      Destination(Icons.settings_rounded, t('Paramètres'), AppRoutes.settings),
    ];

class _FilAriane extends StatelessWidget {
  final Destination accueil, parent;
  final void Function(String) aller;
  const _FilAriane(
      {required this.accueil, required this.parent, required this.aller});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 0),
            child: Row(children: [
              for (final d in [accueil, parent]) ...[
                TextButton(
                    onPressed: () => aller(d.route), child: Text(d.label)),
                Icon(Icons.chevron_right_rounded,
                    size: 16, color: context.textHintColor),
              ],
              Text(t('Détail'),
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor)),
            ]),
          ),
        ),
      );
}

/// Explique un espace fermé ou en lecture seule. Le motif commercial n'est
/// donné qu'aux responsables de l'abonnement.
class _SelonAcces extends ConsumerWidget {
  final Etablissement etab;
  final UserModel user;
  final String chemin;
  final Widget child;
  const _SelonAcces(
      {required this.etab,
      required this.user,
      required this.chemin,
      required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final responsable =
        user.role == UserRole.scolarite && user.peut('abonnement.gerer');
    if (etab.ferme) {
      final libre = chemin == AppRoutes.settings ||
          (responsable &&
              (chemin == AppRoutes.abonnement ||
                  chemin == AppRoutes.assistance));
      if (libre) return child;
      final routeur = ref.read(routerProvider);
      return Material(
        color: Colors.transparent,
        child: EtatVide(
          icone: Icons.lock_clock_rounded,
          titre: t('« {nom} » est fermé pour le moment', {'nom': etab.nom}),
          message: responsable
              ? t('Consultez votre abonnement ou contactez l\'assistance.')
              : t('Vos données sont conservées. Contactez votre administration.'),
          action: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (responsable)
                FilledButton(
                  onPressed: () => routeur.go(AppRoutes.abonnement),
                  child: Text(t('Voir l\'abonnement')),
                ),
              OutlinedButton(
                onPressed: () => routeur.go(AppRoutes.etablissements),
                child: Text(t('Mes établissements')),
              ),
            ],
          ),
        ),
      );
    }
    if (!etab.lectureSeule) return child;
    return Column(children: [
      Material(
        color: AppColors.warning.withAlpha(context.isDark ? 60 : 40),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Icon(Icons.lock_outline_rounded,
                  size: 18, color: context.encre(AppColors.warning)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    responsable
                        ? t(
                            'Espace en lecture seule. Consultez votre abonnement.')
                        : t(
                            'Espace en lecture seule. Contactez votre administration.'),
                    style: TextStyle(
                        fontSize: 13, color: context.textPrimaryColor)),
              ),
            ]),
          ),
        ),
      ),
      Expanded(
        child: MediaQuery.removePadding(
            context: context, removeTop: true, child: child),
      ),
    ]);
  }
}

class _Rail extends ConsumerWidget {
  final List<Destination> liste, communes;
  final String? active;
  final void Function(String) aller;

  /// Propose de rouvrir le panneau complet.
  final bool deployer;
  const _Rail(
      {required this.liste,
      required this.communes,
      required this.active,
      required this.aller,
      required this.deployer});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _FondLateral(
        largeur: 88,
        child: Column(children: [
          const SizedBox(height: 12),
          const LogoUniTrack.compact(taille: 40),
          const SizedBox(height: 8),
          if (deployer) const _BoutonReduire(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final d in [...liste, ...communes])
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
  final bool console;
  final List<Destination> liste, communes;
  final String? active;
  final void Function(String) aller;
  const _PanneauLateral(
      {required this.user,
      required this.console,
      required this.liste,
      required this.communes,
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
            padding: const EdgeInsetsDirectional.fromSTEB(20, 24, 8, 12),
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
              const _BoutonReduire(),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: console
                ? _Espace(
                    titre: t('Console du propriétaire'),
                    detail: t('Tous les établissements'),
                    onTap: () => aller(AppRoutes.etablissements))
                : _Espace(
                    institutionId: ref.watch(institutionIdProvider),
                    titre: ref.watch(etablissementProvider
                        .select((e) => e.valueOrNull?.nom ?? '…')),
                    detail: [
                      ref.watch(anneeEnCoursProvider),
                      libellesRoles(user.roles),
                    ].join(' · '),
                    onTap: () => aller(AppRoutes.etablissements)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final d in [
                  ...liste,
                  ...communes,
                ]) ...[
                  if (d.groupe != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
                      child: Text(d.groupe!,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.textHintColor)),
                    ),
                  _EntreePanneau(
                    d,
                    actif: d.route == active,
                    compteur: d.route == AppRoutes.notifications ? nonLues : 0,
                    onTap: () => aller(d.route),
                  ),
                ],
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

class _BoutonReduire extends ConsumerWidget {
  const _BoutonReduire();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reduite = ref.watch(navigationReduiteProvider);
    return IconButton(
      tooltip: reduite ? t('Agrandir le menu') : t('Réduire le menu'),
      onPressed: () => ref.read(navigationReduiteProvider.notifier).basculer(),
      icon: Icon(reduite ? Icons.menu_rounded : Icons.menu_open_rounded,
          size: 20, color: context.textSecondaryColor),
    );
  }
}

/// Établissement ouvert, année et rôle : toujours visibles. Un appui en change.
class _Espace extends StatelessWidget {
  final String titre, detail, institutionId;
  final VoidCallback onTap;
  const _Espace(
      {required this.titre,
      required this.detail,
      required this.onTap,
      this.institutionId = ''});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        hint: t('Changer d\'établissement'),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.accent.withAlpha(context.isDark ? 34 : 16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              if (institutionId.isNotEmpty) ...[
                LogoEtablissement(institutionId, taille: 34),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimaryColor)),
                    const SizedBox(height: 2),
                    Text(detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: context.textSecondaryColor)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.unfold_more_rounded,
                  size: 18, color: context.textSecondaryColor),
            ]),
          ),
        ),
      );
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
