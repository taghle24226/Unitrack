import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class CreditsScreen extends ConsumerWidget {
  const CreditsScreen({super.key});

  static const _modules = [
    {'nom': 'Mathématiques & Informatique', 'creditsTotal': 11, 'matieres': [
      {'nom': 'Mathématiques', 'credits': 6, 'coeff': 3},
      {'nom': 'Algorithmique', 'credits': 5, 'coeff': 3},
    ]},
    {'nom': 'Systèmes & Réseaux', 'creditsTotal': 9, 'matieres': [
      {'nom': 'Réseaux', 'credits': 4, 'coeff': 2},
      {'nom': 'Systèmes d\'exploitation', 'credits': 5, 'coeff': 3},
    ]},
    {'nom': 'Bases de données', 'creditsTotal': 4, 'matieres': [
      {'nom': 'Bases de données', 'credits': 4, 'coeff': 2},
    ]},
    {'nom': 'Communication', 'creditsTotal': 2, 'matieres': [
      {'nom': 'Anglais technique', 'credits': 2, 'coeff': 1},
    ]},
  ];

  int get _totalCredits => _modules.fold<int>(0, (s, m) => s + (m['creditsTotal'] as int));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Gestion des crédits ECTS'),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_rounded), onPressed: () => context.go(AppRoutes.dashboardScolarite)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Résumé
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(gradient: AppColors.successGradient, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total crédits ce semestre', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    Text('$_totalCredits ECTS', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 28, letterSpacing: -1)),
                  ],
                )),
                const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 48),
              ],
            ),
          ),

          const SizedBox(height: 20),

          ..._modules.asMap().entries.map((entry) {
            final i = entry.key;
            final module = entry.value;
            final color = AppColors.moduleColors[i % AppColors.moduleColors.length];
            final matieres = module['matieres'] as List<Map<String, dynamic>>;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withAlpha(50))),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: color.withAlpha(15),
                        borderRadius: const BorderRadius.only(topLeft: Radius.circular(14), topRight: Radius.circular(14)),
                      ),
                      child: Row(
                        children: [
                          Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                          const SizedBox(width: 10),
                          Expanded(child: Text(module['nom'] as String, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimaryColor))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
                            child: Text('${module['creditsTotal']} ECTS', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                    ...matieres.map((m) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          const SizedBox(width: 22),
                          Expanded(child: Text(m['nom'] as String, style: TextStyle(fontSize: 13, color: context.textPrimaryColor))),
                          Text('Coeff. ${m['coeff']}', style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                          const SizedBox(width: 12),
                          Text('${m['credits']} cr.', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: color)),
                        ],
                      ),
                    )),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 8),

          // Bouton modifier
          OutlinedButton.icon(
            onPressed: () => context.go(AppRoutes.configCalcul),
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Modifier la configuration des crédits'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
