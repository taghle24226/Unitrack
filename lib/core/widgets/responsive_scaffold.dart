import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_colors.dart';

// Breakpoint pour la version web/desktop
const double _kWebBreakpoint = 900.0;

bool isWide(BuildContext context) =>
    MediaQuery.of(context).size.width >= _kWebBreakpoint;

// ── Item de navigation ────────────────────────────────────────────────────────
class NavItem {
  final IconData icon;
  final String label;
  final String route;
  final bool selected;

  const NavItem({
    required this.icon,
    required this.label,
    required this.route,
    this.selected = false,
  });
}

// ── Sidebar gauche (version web) ─────────────────────────────────────────────
class AppSidebar extends StatelessWidget {
  final List<NavItem> items;
  final LinearGradient headerGradient;
  final String roleName;
  final String userName;
  final VoidCallback onLogout;

  const AppSidebar({
    super.key,
    required this.items,
    required this.headerGradient,
    required this.roleName,
    required this.userName,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: double.infinity,
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(right: BorderSide(color: context.borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header sidebar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
            decoration: BoxDecoration(gradient: headerGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.school_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(height: 12),
                const Text('UniTrack',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        letterSpacing: -0.5)),
                const SizedBox(height: 2),
                Text(roleName,
                    style: TextStyle(
                        color: Colors.white.withAlpha(200), fontSize: 12)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 12,
                        backgroundColor: Colors.white24,
                        child: Icon(Icons.person_rounded,
                            color: Colors.white, size: 14),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(userName,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Nav items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                ...items.map((item) => _SidebarItem(item: item)),
              ],
            ),
          ),

          // Footer : déconnexion
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onLogout,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.danger.withAlpha(10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.danger.withAlpha(40)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.logout_rounded,
                        color: AppColors.danger, size: 18),
                    SizedBox(width: 10),
                    Text('Déconnexion',
                        style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w600,
                            fontSize: 13)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final NavItem item;
  const _SidebarItem({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => context.go(item.route),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: item.selected
                ? AppColors.primary.withAlpha(15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(item.icon,
                  size: 20,
                  color: item.selected
                      ? AppColors.primary
                      : context.textSecondaryColor),
              const SizedBox(width: 12),
              Text(item.label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: item.selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: item.selected
                          ? AppColors.primary
                          : context.textPrimaryColor)),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Scaffold responsive ───────────────────────────────────────────────────────
/// Wrapper qui affiche une sidebar sur grands écrans, bottom nav sur mobile.
class ResponsiveScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final List<NavItem> sidebarItems;
  final LinearGradient sidebarGradient;
  final String roleName;
  final String userName;
  final VoidCallback onLogout;
  final Color? backgroundColor;

  const ResponsiveScaffold({
    super.key,
    required this.body,
    required this.sidebarItems,
    required this.sidebarGradient,
    required this.roleName,
    required this.userName,
    required this.onLogout,
    this.appBar,
    this.bottomNavigationBar,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);

    if (wide) {
      return Scaffold(
        backgroundColor: backgroundColor ?? context.bgColor,
        body: Row(
          children: [
            AppSidebar(
              items: sidebarItems,
              headerGradient: sidebarGradient,
              roleName: roleName,
              userName: userName,
              onLogout: onLogout,
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor ?? context.bgColor,
      appBar: appBar,
      bottomNavigationBar: bottomNavigationBar,
      body: body,
    );
  }
}
