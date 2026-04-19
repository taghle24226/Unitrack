import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../auth/providers/auth_provider.dart';

// Matières par défaut si le profil n'en a pas encore
const _defaultMatieres = [
  'Algorithmique',
  'Bases de données',
  'Mathématiques',
  'Réseaux',
];

String _greeting() {
  final h = DateTime.now().hour;
  return (h >= 18 || h < 6) ? 'Bonsoir' : 'Bonjour';
}

class ProfilEnseignantScreen extends ConsumerWidget {
  const ProfilEnseignantScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Mon profil'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEnseignant),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            tooltip: 'Paramètres',
            onPressed: () => context.go(AppRoutes.settings),
          ),
        ],
      ),
      body: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (user) {
          final prenom = user?.prenom ?? '';
          final nom = user?.nom ?? '';
          final initiales =
              '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}'
                  .toUpperCase();
          final matieres =
              (user?.matieres.isNotEmpty == true) ? user!.matieres : _defaultMatieres;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Header ────────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF00BFA5).withAlpha(60),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Avatar
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(30),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withAlpha(80), width: 2),
                      ),
                      child: Center(
                        child: Text(
                          initiales,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 28),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${_greeting()}, $prenom !',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user?.email ?? '',
                      style: TextStyle(
                          color: Colors.white.withAlpha(200), fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(25),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.school_rounded,
                              color: Colors.white, size: 14),
                          SizedBox(width: 6),
                          Text('Enseignant',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── Stats ──────────────────────────────────────────────────────
              Row(
                children: [
                  _StatCard(
                      label: 'Matières',
                      value: '${matieres.length}',
                      unit: '',
                      color: AppColors.primary),
                  const SizedBox(width: 10),
                  _StatCard(
                      label: 'Étudiants',
                      value: '128',
                      unit: '',
                      color: AppColors.success),
                  const SizedBox(width: 10),
                  _StatCard(
                      label: 'Cours',
                      value: '24',
                      unit: '',
                      color: AppColors.secondary),
                ],
              ),

              const SizedBox(height: 20),

              // ── Mes matières ──────────────────────────────────────────────
              _SectionCard(
                title: 'Mes matières',
                icon: Icons.library_books_rounded,
                color: AppColors.primary,
                children: [
                  for (int i = 0; i < matieres.length; i++) ...[
                    _MatiereRow(
                      nom: matieres[i],
                      color: AppColors
                          .moduleColors[i % AppColors.moduleColors.length],
                      onTap: () => context
                          .go('/enseignant/notes/$i'),
                    ),
                    if (i < matieres.length - 1)
                      const Divider(height: 1, indent: 52),
                  ],
                ],
              ),

              const SizedBox(height: 12),

              // ── Informations ──────────────────────────────────────────────
              _SectionCard(
                title: 'Informations',
                icon: Icons.person_outline_rounded,
                color: AppColors.secondary,
                children: [
                  _InfoRow(
                      icon: Icons.badge_rounded,
                      label: 'Prénom',
                      value: user?.prenom ?? '—'),
                  _InfoRow(
                      icon: Icons.badge_outlined,
                      label: 'Nom',
                      value: user?.nom ?? '—'),
                  _InfoRow(
                      icon: Icons.email_rounded,
                      label: 'Email',
                      value: user?.email ?? '—'),
                ],
              ),

              const SizedBox(height: 12),

              // ── Actions ───────────────────────────────────────────────────
              _SectionCard(
                title: 'Actions rapides',
                icon: Icons.flash_on_rounded,
                color: AppColors.accent,
                children: [
                  _ActionRow(
                    icon: Icons.assignment_add,
                    label: 'Créer un devoir',
                    color: AppColors.accent,
                    onTap: () => context.go(AppRoutes.creerDevoir),
                  ),
                  _ActionRow(
                    icon: Icons.add_circle_rounded,
                    label: 'Ajouter un cours',
                    color: AppColors.success,
                    onTap: () => context.go(AppRoutes.creerCours),
                  ),
                  _ActionRow(
                    icon: Icons.settings_rounded,
                    label: "Paramètres de l'application",
                    color: AppColors.primary,
                    onTap: () => context.go(AppRoutes.settings),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // ── Déconnexion ───────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Déconnexion'),
                        content: const Text(
                            'Voulez-vous vraiment vous déconnecter ?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Annuler')),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Déconnecter',
                                style:
                                    TextStyle(color: AppColors.danger)),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && context.mounted) {
                      await ref.read(authServiceProvider).logout();
                      if (context.mounted) context.go(AppRoutes.login);
                    }
                  },
                  icon: const Icon(Icons.logout_rounded,
                      color: AppColors.danger),
                  label: const Text('Se déconnecter',
                      style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.danger),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),

              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

// ── Widgets helpers ───────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label, value, unit;
  final Color color;
  const _StatCard(
      {required this.label,
      required this.value,
      required this.unit,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withAlpha(12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(40)),
        ),
        child: Column(
          children: [
            Text('$value${unit.isNotEmpty ? ' $unit' : ''}',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 15, color: color)),
            const SizedBox(height: 2),
            Text(label,
                style:
                    TextStyle(fontSize: 11, color: color.withAlpha(180))),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<Widget> children;
  const _SectionCard(
      {required this.title,
      required this.icon,
      required this.color,
      required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: color.withAlpha(20),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: color, size: 16),
                ),
                const SizedBox(width: 8),
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimaryColor)),
              ],
            ),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );
  }
}

class _MatiereRow extends StatelessWidget {
  final String nom;
  final Color color;
  final VoidCallback onTap;
  const _MatiereRow(
      {required this.nom, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(nom,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimaryColor)),
            ),
            Icon(Icons.chevron_right_rounded,
                color: context.textHintColor, size: 18),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoRow(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 16, color: context.textSecondaryColor),
          const SizedBox(width: 10),
          Text(label,
              style: TextStyle(
                  fontSize: 13, color: context.textSecondaryColor)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimaryColor)),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionRow(
      {required this.icon,
      required this.label,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500, color: context.textPrimaryColor))),
            Icon(Icons.chevron_right_rounded,
                color: context.textHintColor, size: 18),
          ],
        ),
      ),
    );
  }
}
