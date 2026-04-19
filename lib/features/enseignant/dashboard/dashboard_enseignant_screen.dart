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

class DashboardEnseignantScreen extends ConsumerWidget {
  const DashboardEnseignantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final unread = ref.watch(notificationProvider.notifier).unreadCount;

    final sidebarItems = [
      NavItem(icon: Icons.home_rounded,          label: 'Accueil',           route: AppRoutes.dashboardEnseignant, selected: true),
      NavItem(icon: Icons.calendar_month_rounded,label: 'Mon planning',      route: AppRoutes.edtEnseignant),
      NavItem(icon: Icons.library_books_rounded, label: 'Mes matières',      route: AppRoutes.profilEnseignant),
      NavItem(icon: Icons.add_circle_rounded,    label: 'Ajouter un cours',  route: AppRoutes.creerCours),
      NavItem(icon: Icons.assignment_add,        label: 'Créer un devoir',   route: AppRoutes.creerDevoir),
      NavItem(icon: Icons.edit_note_rounded,     label: 'Saisir les notes',  route: '/enseignant/notes/algo'),
      NavItem(icon: Icons.how_to_reg_rounded,    label: 'Absences',          route: '/enseignant/absences/algo'),
      NavItem(icon: Icons.rate_review_rounded,   label: 'Corriger rendus',   route: '/enseignant/rendus/rendu1'),
      NavItem(icon: Icons.notifications_rounded, label: 'Notifications',     route: AppRoutes.notifications),
      NavItem(icon: Icons.person_rounded,        label: 'Mon profil',        route: AppRoutes.profilEnseignant),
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
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    onLogout: () async {
                      await ref.read(authServiceProvider).logout();
                      if (context.mounted) context.go(AppRoutes.login);
                    },
                    onProfil: () => context.go(AppRoutes.profilEnseignant),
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
                                'Espace enseignant',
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
                  child: _SectionTitle(title: 'Mes actions'),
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
                      icon: Icons.calendar_month_rounded,
                      label: 'Mon planning',
                      sublabel: 'Emploi du temps',
                      gradient: const LinearGradient(
                        colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      onTap: () => context.go(AppRoutes.edtEnseignant),
                    ),
                    _ModuleCard(
                      icon: Icons.library_books_rounded,
                      label: 'Mes matières',
                      sublabel: 'Voir mes cours',
                      gradient: AppColors.primaryGradient,
                      onTap: () => context.go(AppRoutes.profilEnseignant),
                    ),
                    _ModuleCard(
                      icon: Icons.add_circle_rounded,
                      label: 'Ajouter un cours',
                      sublabel: 'Créer du contenu',
                      gradient: AppColors.successGradient,
                      onTap: () => context.go(AppRoutes.creerCours),
                    ),
                    _ModuleCard(
                      icon: Icons.assignment_add,
                      label: 'Créer un devoir',
                      sublabel: 'Nouvelle évaluation',
                      gradient: AppColors.accentGradient,
                      onTap: () => context.go(AppRoutes.creerDevoir),
                    ),
                    _ModuleCard(
                      icon: Icons.edit_note_rounded,
                      label: 'Saisir les notes',
                      sublabel: 'Corriger & noter',
                      gradient: AppColors.amberGradient,
                      onTap: () => context.go('/enseignant/notes/algo'),
                    ),
                    _ModuleCard(
                      icon: Icons.how_to_reg_rounded,
                      label: 'Absences',
                      sublabel: 'Gérer les présences',
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF4757), Color(0xFFFF6B81)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      onTap: () => context.go('/enseignant/absences/algo'),
                    ),
                    _ModuleCard(
                      icon: Icons.rate_review_rounded,
                      label: 'Corriger rendus',
                      sublabel: 'Travaux remis',
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C5CBF), Color(0xFF9B59B6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      onTap: () => context.go('/enseignant/rendus/rendu1'),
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
                  headerGradient: const LinearGradient(
                    colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  roleName: 'Espace enseignant',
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
                    Icon(Icons.school_rounded, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text('UniTrack · Enseignant',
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
            'Espace enseignant',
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
            gradient: AppColors.successGradient,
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
