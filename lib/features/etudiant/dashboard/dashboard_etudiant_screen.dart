import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/providers/notification_provider.dart';
import '../../../core/widgets/responsive_scaffold.dart';
import '../../auth/providers/auth_provider.dart';

class DashboardEtudiantScreen extends ConsumerWidget {
  const DashboardEtudiantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final l10n      = ref.watch(l10nProvider);
    final unread    = ref.watch(notificationProvider.notifier).unreadCount;

    final sidebarItems = [
      NavItem(icon: Icons.home_rounded,       label: 'Accueil',           route: AppRoutes.dashboardEtudiant, selected: true),
      NavItem(icon: Icons.book_rounded,       label: l10n.mySubjects,     route: AppRoutes.matieres),
      NavItem(icon: Icons.grade_rounded,      label: l10n.myGrades,       route: AppRoutes.notes),
      NavItem(icon: Icons.assignment_rounded, label: l10n.myAssignments,  route: AppRoutes.devoirs),
      NavItem(icon: Icons.calendar_month_rounded, label: l10n.schedule,   route: AppRoutes.edt),
      NavItem(icon: Icons.chat_bubble_rounded, label: l10n.chat,          route: AppRoutes.chatList),
      NavItem(icon: Icons.picture_as_pdf_rounded, label: l10n.bulletin,   route: AppRoutes.bulletin),
      NavItem(icon: Icons.location_off_rounded, label: l10n.myAbsences,   route: AppRoutes.absences),
      NavItem(icon: Icons.auto_graph_rounded, label: l10n.prediction,     route: AppRoutes.prediction),
      NavItem(icon: Icons.person_rounded,     label: l10n.profil,         route: AppRoutes.profil),
      NavItem(icon: Icons.notifications_rounded, label: 'Notifications',  route: AppRoutes.notifications),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;

        final mainContent = userAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error:   (e, _) => Center(child: Text('${l10n.error} : $e')),
          data: (user) => CustomScrollView(
            slivers: [
              if (!wide)
                SliverToBoxAdapter(
                  child: _HeaderBanner(
                    prenom:   user?.prenom ?? '',
                    filiere:  user?.filiere ?? '',
                    niveau:   user?.niveau ?? '',
                    l10n:     l10n,
                    unread:   unread,
                    onNotif:  () => context.go(AppRoutes.notifications),
                    onLogout: () async {
                      await ref.read(authServiceProvider).logout();
                      if (context.mounted) context.go(AppRoutes.login);
                    },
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
                                l10n.greeting(user?.prenom ?? ''),
                                style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    color: context.textPrimaryColor,
                                    letterSpacing: -0.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${user?.filiere ?? ''} · ${user?.niveau ?? ''}',
                                style: TextStyle(
                                    fontSize: 14,
                                    color: context.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                        // Cloche notifications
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

              // ── Stats ────────────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 0, wide ? 24 : 16, 8),
                  child: Row(
                    children: [
                      _StatCard(label: l10n.average,    value: '--/20', icon: Icons.trending_up_rounded,      gradient: AppColors.primaryGradient),
                      const SizedBox(width: 12),
                      _StatCard(label: l10n.credits,    value: '--',    icon: Icons.workspace_premium_rounded, gradient: AppColors.successGradient),
                      const SizedBox(width: 12),
                      _StatCard(label: l10n.myAbsences, value: '--',    icon: Icons.event_busy_rounded,        gradient: AppColors.accentGradient),
                    ],
                  ),
                ),
              ),

              // ── Titre section ─────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(wide ? 24 : 16, 16, wide ? 24 : 16, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(l10n.quickActions,
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimaryColor,
                              letterSpacing: -0.3)),
                    ],
                  ),
                ),
              ),

              // ── Grille modules ────────────────────────────────────────────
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
                    _ModuleCard(icon: Icons.book_rounded,           label: l10n.mySubjects,    sublabel: 'Cours & ressources', gradient: AppColors.primaryGradient,  onTap: () => context.go(AppRoutes.matieres)),
                    _ModuleCard(icon: Icons.assignment_rounded,     label: l10n.myAssignments, sublabel: 'À rendre',           gradient: AppColors.accentGradient,   onTap: () => context.go(AppRoutes.devoirs)),
                    _ModuleCard(icon: Icons.calendar_month_rounded, label: l10n.schedule,      sublabel: 'Semaine en cours',   gradient: AppColors.successGradient,  onTap: () => context.go(AppRoutes.edt)),
                    _ModuleCard(
                      icon: Icons.chat_bubble_rounded,
                      label: l10n.chat,
                      sublabel: 'Chat & discussions',
                      gradient: const LinearGradient(colors: [Color(0xFF7C5CBF), Color(0xFF9B59B6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      onTap: () => context.go(AppRoutes.chatList),
                    ),
                    _ModuleCard(icon: Icons.grade_rounded,          label: l10n.myGrades,      sublabel: 'Résultats',          gradient: AppColors.amberGradient,    onTap: () => context.go(AppRoutes.notes)),
                    _ModuleCard(
                      icon: Icons.picture_as_pdf_rounded,
                      label: l10n.bulletin,
                      sublabel: 'Relevé de notes',
                      gradient: const LinearGradient(colors: [Color(0xFF00BFA5), Color(0xFF00897B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      onTap: () => context.go(AppRoutes.bulletin),
                    ),
                    _ModuleCard(
                      icon: Icons.location_off_rounded,
                      label: l10n.myAbsences,
                      sublabel: 'Suivi présences',
                      gradient: const LinearGradient(colors: [Color(0xFFFF4757), Color(0xFFFF6B81)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      onTap: () => context.go(AppRoutes.absences),
                    ),
                    _ModuleCard(
                      icon: Icons.auto_graph_rounded,
                      label: l10n.prediction,
                      sublabel: 'Simuler mes notes',
                      gradient: const LinearGradient(colors: [Color(0xFF26de81), Color(0xFF20bf6b)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      onTap: () => context.go(AppRoutes.prediction),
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
                  headerGradient: AppColors.primaryGradient,
                  roleName: 'Espace étudiant',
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
          bottomNavigationBar: _BottomNav(
            l10n: l10n,
            onMatieres: () => context.go(AppRoutes.matieres),
            onNotes:    () => context.go(AppRoutes.notes),
            onDevoirs:  () => context.go(AppRoutes.devoirs),
            onProfil:   () => context.go(AppRoutes.profil),
          ),
          body: mainContent,
        );
      },
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────────
class _HeaderBanner extends StatelessWidget {
  final String prenom, filiere, niveau;
  final AppLocalizations l10n;
  final int unread;
  final VoidCallback onNotif, onLogout;

  const _HeaderBanner({
    required this.prenom,
    required this.filiere,
    required this.niveau,
    required this.l10n,
    required this.unread,
    required this.onNotif,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withAlpha(60),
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
                    Text('UniTrack',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const Spacer(),
              // Cloche avec badge
              GestureDetector(
                onTap: onNotif,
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
                    if (unread > 0)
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
                            child: Text('$unread',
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
            l10n.greeting(prenom),
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5),
          ),
          const SizedBox(height: 4),
          Text(
            '$filiere · $niveau',
            style: TextStyle(
                fontSize: 13,
                color: Colors.white.withAlpha(200),
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

// ── Stat card ─────────────────────────────────────────────────────────────────
class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final LinearGradient gradient;

  const _StatCard(
      {required this.label,
      required this.value,
      required this.icon,
      required this.gradient});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: Colors.white, size: 14),
            ),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                    letterSpacing: -0.5)),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: context.textSecondaryColor,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// ── Bottom nav ────────────────────────────────────────────────────────────────
class _BottomNav extends StatelessWidget {
  final AppLocalizations l10n;
  final VoidCallback onMatieres, onNotes, onDevoirs, onProfil;

  const _BottomNav({
    required this.l10n,
    required this.onMatieres,
    required this.onNotes,
    required this.onDevoirs,
    required this.onProfil,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(top: BorderSide(color: context.borderColor)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 10,
              offset: const Offset(0, -2)),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavItem(icon: Icons.home_rounded,       label: 'Accueil',           selected: true,  onTap: () {}),
            _NavItem(icon: Icons.book_rounded,       label: l10n.mySubjects,     selected: false, onTap: onMatieres),
            _NavItem(icon: Icons.grade_rounded,      label: l10n.myGrades,       selected: false, onTap: onNotes),
            _NavItem(icon: Icons.assignment_rounded, label: l10n.myAssignments,  selected: false, onTap: onDevoirs),
            _NavItem(icon: Icons.person_rounded,     label: l10n.profil,         selected: false, onTap: onProfil),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withAlpha(15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                color: selected ? AppColors.primary : AppColors.textHint,
                size: 22),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.normal,
                    color: selected
                        ? AppColors.primary
                        : AppColors.textHint)),
          ],
        ),
      ),
    );
  }
}

// ── Module card ───────────────────────────────────────────────────────────────
class _ModuleCard extends StatelessWidget {
  final IconData icon;
  final String label, sublabel;
  final LinearGradient gradient;
  final VoidCallback onTap;

  const _ModuleCard(
      {required this.icon,
      required this.label,
      required this.sublabel,
      required this.gradient,
      required this.onTap});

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
          border: Border.all(color: baseColor.withAlpha(40)),
          boxShadow: [
            BoxShadow(
                color: baseColor.withAlpha(18),
                blurRadius: 10,
                offset: const Offset(0, 4)),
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
                  borderRadius: BorderRadius.circular(10)),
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
