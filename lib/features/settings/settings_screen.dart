import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/settings_provider.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../auth/providers/auth_provider.dart';
import '../../models/user_model.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final locale    = ref.watch(localeProvider);
    final isDark    = themeMode == ThemeMode.dark;
    final userAsync = ref.watch(currentUserProvider);
    final l10n      = ref.watch(l10nProvider);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(l10n.settings),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () {
            final user = userAsync.valueOrNull;
            if (user == null) {
              context.go(AppRoutes.login);
            } else {
              switch (user.role) {
                case UserRole.etudiant:
                  context.go(AppRoutes.profil);
                case UserRole.enseignant:
                  context.go(AppRoutes.profilEnseignant);
                case UserRole.scolarite:
                  context.go(AppRoutes.profilScolarite);
              }
            }
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Apparence ─────────────────────────────────────────────────
          _SectionLabel(title: l10n.appearance),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.borderColor),
            ),
            child: SwitchListTile(
              secondary: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.primary.withAlpha(20)
                      : AppColors.amber.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: isDark ? AppColors.primary : AppColors.amber,
                  size: 18,
                ),
              ),
              title: Text(l10n.darkMode,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(
                  isDark ? l10n.darkModeOn : l10n.darkModeOff,
                  style: const TextStyle(fontSize: 12)),
              value: isDark,
              activeThumbColor: AppColors.primary,
              activeTrackColor: AppColors.primary.withAlpha(60),
              onChanged: (_) => ref.read(themeProvider.notifier).toggle(),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),

          const SizedBox(height: 20),

          // ── Langue ────────────────────────────────────────────────────
          _SectionLabel(title: l10n.language),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              children: supportedLocales.asMap().entries.map((entry) {
                final i       = entry.key;
                final loc     = entry.value;
                final code    = loc.languageCode;
                final name    = languageNames[code] ?? code;
                final flag    = languageFlags[code] ?? '';
                final selected = locale.languageCode == code;
                final isLast  = i == supportedLocales.length - 1;
                return Column(
                  children: [
                    ListTile(
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.primary.withAlpha(15)
                              : context.surfaceVariantColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                            child: Text(flag,
                                style: const TextStyle(fontSize: 18))),
                      ),
                      title: Text(name,
                          style: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                              fontSize: 14)),
                      trailing: selected
                          ? Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.check_rounded,
                                  color: Colors.white, size: 14),
                            )
                          : Icon(Icons.radio_button_unchecked,
                              color: context.textHintColor, size: 20),
                      onTap: () =>
                          ref.read(localeProvider.notifier).setLocale(code),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    if (!isLast)
                      const Divider(height: 1, indent: 60),
                  ],
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 20),

          // ── Notifications ─────────────────────────────────────────────
          _SectionLabel(title: l10n.notificationsSection),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              children: [
                _ToggleRow(
                  icon: Icons.assignment_rounded,
                  iconColor: AppColors.accent,
                  label: l10n.notifAssignments,
                  value: true,
                  isFirst: true,
                  onChanged: (_) {},
                ),
                const Divider(height: 1, indent: 60),
                _ToggleRow(
                  icon: Icons.grade_rounded,
                  iconColor: AppColors.success,
                  label: l10n.notifGrades,
                  value: true,
                  onChanged: (_) {},
                ),
                const Divider(height: 1, indent: 60),
                _ToggleRow(
                  icon: Icons.chat_bubble_rounded,
                  iconColor: AppColors.secondary,
                  label: l10n.notifMessages,
                  value: false,
                  isLast: true,
                  onChanged: (_) {},
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── À propos ──────────────────────────────────────────────────
          _SectionLabel(title: l10n.about),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.borderColor),
            ),
            child: Column(
              children: [
                _InfoTile(
                    icon: Icons.info_outline_rounded,
                    label: l10n.version,
                    value: '1.0.0',
                    isFirst: true),
                const Divider(height: 1, indent: 60),
                _InfoTile(
                    icon: Icons.code_rounded,
                    label: l10n.builtWith,
                    value: 'Flutter & Firebase'),
                const Divider(height: 1, indent: 60),
                const _InfoTile(
                    icon: Icons.school_rounded,
                    label: 'UniTrack',
                    value: '© 2026',
                    isLast: true),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Widgets helpers ───────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String title;
  const _SectionLabel({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: context.textSecondaryColor,
          letterSpacing: 0.8),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final bool value;
  final bool isFirst;
  final bool isLast;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onChanged,
    this.isFirst = false,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      secondary: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: iconColor.withAlpha(20),
            borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      value: value,
      activeThumbColor: AppColors.primary,
      activeTrackColor: AppColors.primary.withAlpha(60),
      onChanged: onChanged,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(isFirst ? 14 : 0),
          topRight: Radius.circular(isFirst ? 14 : 0),
          bottomLeft: Radius.circular(isLast ? 14 : 0),
          bottomRight: Radius.circular(isLast ? 14 : 0),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final bool isFirst, isLast;
  const _InfoTile(
      {required this.icon,
      required this.label,
      required this.value,
      this.isFirst = false,
      this.isLast = false});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: context.surfaceVariantColor,
            borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, color: context.textSecondaryColor, size: 18),
      ),
      title: Text(label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      trailing: Text(value,
          style:
              TextStyle(fontSize: 12, color: context.textSecondaryColor)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(isFirst ? 14 : 0),
          topRight: Radius.circular(isFirst ? 14 : 0),
          bottomLeft: Radius.circular(isLast ? 14 : 0),
          bottomRight: Radius.circular(isLast ? 14 : 0),
        ),
      ),
    );
  }
}
