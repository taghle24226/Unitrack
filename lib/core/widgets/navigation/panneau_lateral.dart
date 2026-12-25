part of '../responsive_scaffold.dart';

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
