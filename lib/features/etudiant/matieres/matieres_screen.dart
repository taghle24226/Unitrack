import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class MatieresScreen extends StatelessWidget {
  const MatieresScreen({super.key});

  static const _modules = [
    {'titre': 'Mathématiques', 'code': 'MATH', 'credits': 6, 'enseignant': 'Dr. Benali', 'colorIdx': 0},
    {'titre': 'Algorithmique', 'code': 'ALGO', 'credits': 5, 'enseignant': 'Dr. Cherif', 'colorIdx': 1},
    {'titre': 'Bases de données', 'code': 'BDD', 'credits': 4, 'enseignant': 'Dr. Mounir', 'colorIdx': 2},
    {'titre': 'Réseaux', 'code': 'RES', 'credits': 4, 'enseignant': 'Dr. Kaci', 'colorIdx': 3},
    {'titre': 'Systèmes d\'exploitation', 'code': 'SE', 'credits': 5, 'enseignant': 'Dr. Hamdi', 'colorIdx': 4},
    {'titre': 'Anglais technique', 'code': 'ANG', 'credits': 2, 'enseignant': 'Dr. Salhi', 'colorIdx': 5},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Mes matières'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Résumé
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Semestre en cours',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                      Text(
                        '6 matières ce semestre',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_modules.fold<int>(0, (s, m) => s + (m['credits'] as int))} crédits',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),

          // Liste des matières
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _modules.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final m = _modules[i];
                final color = AppColors.moduleColors[m['colorIdx'] as int];
                return _MatiereCard(
                  titre: m['titre'] as String,
                  code: m['code'] as String,
                  credits: m['credits'] as int,
                  enseignant: m['enseignant'] as String,
                  color: color,
                  onTap: () => context.go('/etudiant/matieres/$i'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MatiereCard extends StatelessWidget {
  final String titre, code, enseignant;
  final int credits;
  final Color color;
  final VoidCallback onTap;

  const _MatiereCard({
    required this.titre,
    required this.code,
    required this.credits,
    required this.enseignant,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withAlpha(40)),
          boxShadow: [
            BoxShadow(color: color.withAlpha(15), blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withAlpha(20),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  code.substring(0, code.length > 3 ? 3 : code.length),
                  style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimaryColor)),
                  const SizedBox(height: 3),
                  Text(enseignant, style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('$credits cr.', style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                const SizedBox(height: 6),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textHint, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
