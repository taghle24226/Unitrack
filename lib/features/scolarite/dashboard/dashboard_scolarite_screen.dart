import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/notification_provider.dart';
import '../../../core/widgets/responsive_scaffold.dart';
import '../../auth/providers/auth_provider.dart';

String _greeting() {
  final h = DateTime.now().hour;
  return (h >= 18 || h < 6) ? 'Bonsoir' : 'Bonjour';
}

class DashboardScolariteScreen extends ConsumerWidget {
  const DashboardScolariteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final unread = ref.watch(notificationProvider.notifier).unreadCount;

    const scolariteGradient = LinearGradient(
      colors: [Color(0xFF7C5CBF), Color(0xFF4F6EF7)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    final sidebarItems = [
      NavItem(icon: Icons.home_rounded,              label: 'Accueil',           route: AppRoutes.dashboardScolarite, selected: true),
      NavItem(icon: Icons.people_alt_rounded,        label: 'Étudiants',         route: AppRoutes.publierResultats),
      NavItem(icon: Icons.tune_rounded,              label: 'Config calcul',      route: AppRoutes.configCalcul),
      NavItem(icon: Icons.stars_rounded,             label: 'Crédits ECTS',      route: AppRoutes.credits),
      NavItem(icon: Icons.publish_rounded,           label: 'Publier résultats', route: AppRoutes.publierResultats),
      NavItem(icon: Icons.calendar_view_week_rounded, label: 'Publier EDT',      route: AppRoutes.publierEdt),
      NavItem(icon: Icons.analytics_rounded,         label: 'Statistiques',      route: AppRoutes.credits),
      NavItem(icon: Icons.notifications_rounded,     label: 'Notifications',     route: AppRoutes.notifications),
      NavItem(icon: Icons.person_rounded,            label: 'Mon profil',        route: AppRoutes.profilScolarite),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;

        final mainContent = userAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Erreur : $e')),
          data: (user) => CustomScrollView(
            slivers: [
              if (!wide)
                SliverToBoxAdapter(
                  child: _HeaderBanner(
                    prenom: user?.prenom ?? '',
                    greeting: _greeting(),
                    unreadCount: unread,
                    gradient: scolariteGradient,
                    onLogout: () async {
                      await ref.read(authServiceProvider).logout();
                      if (context.mounted) context.go(AppRoutes.login);
                    },
                    onProfil: () => context.go(AppRoutes.profilScolarite),
                    onNotifications: () => context.go(AppRoutes.notifications),
                  ),
                ),

              if (wide)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_greeting()}, ${user?.prenom ?? ''} !',
                                style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    color: context.textPrimaryColor,
                                    letterSpacing: -0.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Administration scolaire',
                                style: TextStyle(
                                    fontSize: 14,
                                    color: context.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            IconButton(
                              icon: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: context.surfaceColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: context.borderColor),
                                ),
                                child: Icon(Icons.notifications_rounded,
                                    color: context.textPrimaryColor, size: 20),
                              ),
                              onPressed: () => context.go(AppRoutes.notifications),
                            ),
                            if (unread > 0)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: const BoxDecoration(
                                      color: Color(0xFFFF4757),
                                      shape: BoxShape.circle),
                                  child: Center(
                                    child: Text('$unread',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 8,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 8),
                  child: _SectionTitle(title: 'Gestion académique'),
                ),
              ),

              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 16),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: wide ? 4 : 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: wide ? 1.4 : 1.55,
                  ),
                  delegate: SliverChildListDelegate([
                    _ModuleCard(
                      icon: Icons.people_alt_rounded,
                      label: 'Étudiants',
                      sublabel: 'Liste & gestion',
                      gradient: AppColors.primaryGradient,
                      onTap: () => context.go(AppRoutes.publierResultats),
                    ),
                    _ModuleCard(
                      icon: Icons.tune_rounded,
                      label: 'Config calcul',
                      sublabel: 'Règles de notation',
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C5CBF), Color(0xFF9B59B6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      onTap: () => context.go(AppRoutes.configCalcul),
                    ),
                    _ModuleCard(
                      icon: Icons.stars_rounded,
                      label: 'Crédits ECTS',
                      sublabel: 'Gestion des crédits',
                      gradient: AppColors.successGradient,
                      onTap: () => context.go(AppRoutes.credits),
                    ),
                    _ModuleCard(
                      icon: Icons.publish_rounded,
                      label: 'Publier résultats',
                      sublabel: 'Diffuser les notes',
                      gradient: AppColors.accentGradient,
                      onTap: () => context.go(AppRoutes.publierResultats),
                    ),
                    _ModuleCard(
                      icon: Icons.calendar_view_week_rounded,
                      label: 'Publier EDT',
                      sublabel: 'Emplois du temps',
                      gradient: AppColors.amberGradient,
                      onTap: () => context.go(AppRoutes.publierEdt),
                    ),
                    _ModuleCard(
                      icon: Icons.analytics_rounded,
                      label: 'Statistiques',
                      sublabel: "Vue d'ensemble",
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      onTap: () => context.go(AppRoutes.credits),
                    ),
                  ]),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        );

        if (wide) {
          return Scaffold(
            backgroundColor: context.bgColor,
            body: Row(
              children: [
                AppSidebar(
                  items: sidebarItems,
                  headerGradient: scolariteGradient,
                  roleName: 'Administration scolaire',
                  userName: userAsync.valueOrNull?.prenom ?? '',
                  onLogout: () async {
                    await ref.read(authServiceProvider).logout();
                    if (context.mounted) context.go(AppRoutes.login);
                  },
                ),
                Expanded(child: mainContent),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: context.bgColor,
          body: mainContent,
        );
      },
    );
  }
}

class _HeaderBanner extends StatelessWidget {
  final String prenom, greeting;
  final LinearGradient gradient;
  final int unreadCount;
  final VoidCallback onLogout, onProfil, onNotifications;

  const _HeaderBanner({
    required this.prenom,
    required this.greeting,
    required this.gradient,
    required this.unreadCount,
    required this.onLogout,
    required this.onProfil,
    required this.onNotifications,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      padding: const EdgeInsets.all(20),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.admin_panel_settings_rounded,
                        color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text('UniTrack · Scolarité',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onNotifications,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(30),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.notifications_rounded,
                          color: Colors.white, size: 18),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: const BoxDecoration(
                              color: Color(0xFFFF4757),
                              shape: BoxShape.circle),
                          child: Center(
                            child: Text('$unreadCount',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onProfil,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.person_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onLogout,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.logout_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '$greeting, $prenom !',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Administration scolaire',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withAlpha(200),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C5CBF), Color(0xFF4F6EF7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: context.textPrimaryColor,
                letterSpacing: -0.3)),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final IconData icon;
  final String label, sublabel;
  final LinearGradient gradient;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = gradient.colors.first;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: baseColor.withAlpha(40), width: 1),
          boxShadow: [
            BoxShadow(
              color: baseColor.withAlpha(18),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(sublabel,
                    style: TextStyle(
                        fontSize: 11, color: context.textSecondaryColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
