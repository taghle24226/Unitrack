import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../providers/notification_provider.dart';
import '../providers/recherche_provider.dart';
import '../router.dart';
import 'marque.dart';
import 'responsive_scaffold.dart';
import 'ui.dart';
import 'verre.dart';

/// Demande confirmation puis ferme la session. Le routeur ramène seul à
/// l'écran de connexion.
Future<void> seDeconnecter(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authServiceProvider);
  if (await confirmer(
    context,
    titre: t('Déconnexion'),
    message: t('Voulez-vous vraiment vous déconnecter ?'),
    action: t('Se déconnecter'),
    danger: true,
  )) {
    await auth.logout();
  }
}

/// Depuis la navigation, placée au-dessus des écrans.
Future<void> seDeconnecterDepuisCadre(WidgetRef ref) async {
  final contexte =
      ref.read(routerProvider).routerDelegate.navigatorKey.currentContext;
  if (contexte != null) await seDeconnecter(contexte, ref);
}

/// Raccourci de l'accueil.
class ActionAccueil {
  final IconData icone;
  final String label;
  final String route;

  const ActionAccueil(this.icone, this.label, this.route);
}

/// Accueil commun aux trois espaces : la prochaine action utile d'abord, puis
/// le suivi, puis les raccourcis.
///
/// Sur un écran large, [principal] et [suivi] se placent côte à côte.
class TableauDeBord extends ConsumerWidget {
  final String Function(UserModel) sousTitre;
  final List<Widget> principal;
  final List<Widget> suivi;

  /// `null` : toutes les pages de l'espace absentes de la barre.
  final List<ActionAccueil>? actions;

  const TableauDeBord({
    super.key,
    required this.sousTitre,
    required this.principal,
    this.actions,
    this.suivi = const [],
  });

  static List<Widget> _espaces(List<Widget> sections) => [
        for (final (i, s) in sections.indexed) ...[
          if (i > 0) const SizedBox(height: 24),
          s,
        ],
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        backgroundColor: Colors.transparent,
        body: VueAsync(
          valeur: ref.watch(currentUserProvider),
          reessayer: () => relireSession(ref),
          contenu: (user) {
            // Bref instant entre la fermeture de session et la redirection.
            if (user == null) return const SizedBox.shrink();
            return LayoutBuilder(builder: (context, c) {
              final zone = MediaQuery.paddingOf(context);
              final deuxColonnes = c.maxWidth >= 840;
              final marge = c.maxWidth >= 600 ? 24.0 : 16.0;
              final libre = (c.maxWidth - (deuxColonnes ? 1120 : 680)) / 2;
              final cote = libre > marge ? libre : marge;
              // Seulement ce que la navigation visible n'offre pas déjà.
              final telephone =
                  FormatEcran.de(context) == FormatEcran.telephone;
              final destinations = destinationsDe(user,
                  assistant: ref
                      .watch(experimentalProvider.select((e) => e.assistant)),
                  frais: ref.watch(etablissementProvider
                      .select((e) => e.valueOrNull?.fraisActifs ?? false)));
              final visibles = {
                for (final d in destinations)
                  if (!telephone || d.principale) d.route,
              };
              final utiles = [
                // L'administration n'a pas de liste à tenir : ses raccourcis
                // sont les pages que ses droits ouvrent.
                for (final a in actions ??
                    [
                      for (final d in destinations)
                        ActionAccueil(d.icone, d.label, d.route),
                    ])
                  if (!visibles.contains(a.route)) a,
              ];
              final sigle = ref.watch(etablissementProvider
                  .select((e) => e.valueOrNull?.court ?? ''));
              final raccourcis = [if (utiles.isNotEmpty) _Raccourcis(utiles)];
              return CustomScrollView(
                slivers: [
                  _Entete(
                    titre: salutationDuMoment(
                        user.prenom, ref.watch(horlogeProvider)()),
                    sousTitre: [
                      if (sigle.isNotEmpty) sigle,
                      ref.watch(anneeEnCoursProvider),
                      sousTitre(user),
                    ].join(' · '),
                    marge: cote,
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(cote + zone.left, 16,
                        cote + zone.right, 24 + zone.bottom),
                    sliver: SliverToBoxAdapter(
                      child: deuxColonnes
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: _espaces(principal)),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children:
                                          _espaces([...suivi, ...raccourcis])),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _espaces(
                                  [...principal, ...suivi, ...raccourcis]),
                            ),
                    ),
                  ),
                ],
              );
            });
          },
        ),
      );
}

/// En-tête compact de verre : le contenu défile dessous.
class _Entete extends ConsumerWidget {
  final String titre, sousTitre;
  final double marge;
  const _Entete(
      {required this.titre, required this.sousTitre, required this.marge});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final telephone = FormatEcran.de(context) == FormatEcran.telephone;
    // La hauteur suit la taille de texte, dans une limite raisonnable.
    final echelle =
        MediaQuery.textScalerOf(context).scale(14).clamp(14, 26) / 14;
    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      toolbarHeight: 24 + 40 * echelle,
      titleSpacing: marge,
      flexibleSpace: const FondBarre(),
      title: Row(children: [
        if (telephone) ...[
          const LogoUniTrack.compact(taille: 40),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 19,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: context.textPrimaryColor)),
              Text(sousTitre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                      color: context.textSecondaryColor)),
            ],
          ),
        ),
      ]),
      actions: [
        BoutonEntete(
          icone: Icons.notifications_rounded,
          infobulle: t('Notifications'),
          compteur: ref.watch(unreadCountProvider),
          onPressed: () => context.ouvrir(AppRoutes.notifications),
        ),
        // Sur un écran plus large, la navigation porte cette action.
        if (telephone)
          BoutonEntete(
            icone: Icons.logout_rounded,
            infobulle: t('Se déconnecter'),
            onPressed: () => seDeconnecter(context, ref),
          ),
        SizedBox(width: marge - 8),
      ],
    );
  }
}

/// Bouton d'en-tête de 48 × 48 points, avec pastille facultative.
class BoutonEntete extends StatelessWidget {
  final IconData icone;
  final String infobulle;
  final int compteur;
  final VoidCallback onPressed;

  const BoutonEntete({
    super.key,
    required this.icone,
    required this.infobulle,
    required this.onPressed,
    this.compteur = 0,
  });

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: compteur > 0
            ? '$infobulle (${tn(compteur, '{n} non lue', '{n} non lues')})'
            : infobulle,
        onPressed: onPressed,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: Badge(
          isLabelVisible: compteur > 0,
          label: Text(compteur > 99 ? '99+' : '$compteur'),
          backgroundColor: AppColors.dangerFonce,
          textColor: Colors.white,
          child: Icon(icone, color: context.textPrimaryColor, size: 22),
        ),
      );
}

class _Raccourcis extends StatelessWidget {
  final List<ActionAccueil> actions;
  const _Raccourcis(this.actions);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TitreSection(t('Raccourcis')),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, c) {
            // Le texte agrandi passe à moins de colonnes plutôt que d'être
            // coupé.
            final echelle = MediaQuery.textScalerOf(context).scale(14) / 14;
            final colonnes = (c.maxWidth / (136 * echelle)).floor().clamp(1, 4);
            final largeur = (c.maxWidth - 8 * (colonnes - 1)) / colonnes;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in actions)
                  SizedBox(
                      width: largeur.floorToDouble(),
                      child: _tuile(context, a)),
              ],
            );
          }),
        ],
      );

  Widget _tuile(BuildContext context, ActionAccueil a) => Carte(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        rayon: 16,
        onTap: () => context.ouvrir(a.route),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 28),
          child: Row(children: [
            Icon(a.icone, size: 20, color: context.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(a.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimaryColor)),
            ),
          ]),
        ),
      );
}

/// Carte mise en avant en tête d'accueil : une seule par écran.
class CarteHeros extends StatelessWidget {
  final String surtitre, titre;
  final IconData icone;
  final List<(IconData, String)> details;
  final VoidCallback? onTap;
  final List<Widget> actions;

  const CarteHeros({
    super.key,
    required this.surtitre,
    required this.titre,
    required this.icone,
    this.details = const [],
    this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final rayon = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: context.accentDegrade,
        borderRadius: rayon,
        boxShadow: [
          BoxShadow(
            color: context.accentFond.withAlpha(context.isDark ? 50 : 60),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: rayon,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(icone, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(surtitre,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ),
                  if (onTap != null)
                    const Icon(Icons.chevron_right_rounded,
                        color: Colors.white, size: 20),
                ]),
                const SizedBox(height: 10),
                Text(titre,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5)),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      for (final (i, texte) in details)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(i, color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(texte,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                    fontWeight: FontWeight.w500)),
                          ),
                        ]),
                    ],
                  ),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton posé sur une [CarteHeros].
class BoutonHeros extends StatelessWidget {
  final IconData icone;
  final String label;
  final VoidCallback onPressed;
  const BoutonHeros(this.icone, this.label, this.onPressed, {super.key});

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: context.accentFond,
        ),
        onPressed: onPressed,
        icon: Icon(icone, size: 18),
        label: Text(label),
      );
}

/// Section d'accueil : un titre, un lien vers la liste complète, et quelques
/// lignes ou un état vide.
class SectionAccueil<T> extends StatelessWidget {
  final String titre;
  final int? compteur;
  final String? lien;
  final VoidCallback? onLien;
  final AsyncValue<List<T>> valeur;
  final Widget Function(T) ligne;
  final int maximum;
  final IconData iconeVide;
  final String vide;

  const SectionAccueil({
    super.key,
    required this.titre,
    required this.valeur,
    required this.ligne,
    required this.vide,
    this.iconeVide = Icons.check_circle_outline_rounded,
    this.compteur,
    this.lien,
    this.onLien,
    this.maximum = 3,
  });

  @override
  Widget build(BuildContext context) {
    final liste = valeur.valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitreSection(
          compteur == null || compteur == 0 ? titre : '$titre · $compteur',
          action: onLien == null
              ? null
              : TextButton(
                  onPressed: onLien, child: Text(lien ?? t('Tout voir'))),
        ),
        const SizedBox(height: 8),
        Carte(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: switch ((valeur, liste)) {
            (AsyncError(), null) => _etat(
                context, Icons.cloud_off_rounded, t('Chargement impossible')),
            (_, null) => const Padding(
                padding: EdgeInsets.all(20),
                child: LinearProgressIndicator(),
              ),
            (_, final l?) when l.isEmpty => _etat(context, iconeVide, vide),
            (_, final l?) => Column(children: [
                for (final (i, e) in l.take(maximum).indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  ligne(e),
                ],
              ]),
          },
        ),
      ],
    );
  }

  Widget _etat(BuildContext context, IconData icone, String texte) => Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(icone, size: 22, color: context.textHintColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texte,
                style:
                    TextStyle(fontSize: 14, color: context.textSecondaryColor)),
          ),
        ]),
      );
}

/// Ligne d'une [SectionAccueil].
class LigneAccueil extends StatelessWidget {
  final IconData icone;
  final Color couleur;
  final String titre;
  final String detail;
  final Widget? fin;
  final VoidCallback onTap;

  const LigneAccueil({
    super.key,
    required this.icone,
    required this.couleur,
    required this.titre,
    required this.detail,
    required this.onTap,
    this.fin,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Icon(icone, size: 22, color: context.encre(couleur)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimaryColor)),
                  const SizedBox(height: 2),
                  Text(detail,
                      style: TextStyle(
                          fontSize: 13, color: context.textSecondaryColor)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            fin ??
                Icon(Icons.chevron_right_rounded,
                    size: 20, color: context.textHintColor),
          ]),
        ),
      );
}

String salutationDuMoment(String prenom, DateTime maintenant) {
  final h = maintenant.hour;
  return h >= 18 || h < 6
      ? t('Bonsoir, {prenom}', {'prenom': prenom})
      : t('Bonjour, {prenom}', {'prenom': prenom});
}
