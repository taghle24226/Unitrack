import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class AbsencesScreen extends StatelessWidget {
  const AbsencesScreen({super.key});

  static const _absences = [
    {'matiere': 'Mathématiques', 'seances': 2, 'justifiees': 1, 'colorIdx': 0},
    {'matiere': 'Algorithmique', 'seances': 0, 'justifiees': 0, 'colorIdx': 1},
    {'matiere': 'Bases de données', 'seances': 3, 'justifiees': 2, 'colorIdx': 2},
    {'matiere': 'Réseaux', 'seances': 1, 'justifiees': 0, 'colorIdx': 3},
    {'matiere': 'Systèmes d\'exploitation', 'seances': 1, 'justifiees': 1, 'colorIdx': 4},
    {'matiere': 'Anglais technique', 'seances': 0, 'justifiees': 0, 'colorIdx': 5},
  ];

  int get _totalAbsences => _absences.fold(0, (s, a) => s + (a['seances'] as int));
  int get _justifiees => _absences.fold(0, (s, a) => s + (a['justifiees'] as int));
  int get _injustifiees => _totalAbsences - _justifiees;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Mes absences'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Résumé global
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.danger, AppColors.danger.withAlpha(180)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total absences', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      Text(
                        '$_totalAbsences séances',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 24, letterSpacing: -0.5),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _Badge(label: '$_justifiees justifiées', color: AppColors.success),
                    const SizedBox(height: 6),
                    _Badge(label: '$_injustifiees injustifiées', color: Colors.orange),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'Par matière',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimaryColor),
          ),
          const SizedBox(height: 12),

          ..._absences.map((a) {
            final color = AppColors.moduleColors[a['colorIdx'] as int];
            final seances = a['seances'] as int;
            final justif = a['justifiees'] as int;
            final injustif = seances - justif;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: seances > 2 ? AppColors.danger.withAlpha(60) : context.borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color.withAlpha(20),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          '$seances',
                          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a['matiere'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: context.textPrimaryColor)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _SmallBadge(label: '$justif just.', color: AppColors.success),
                              const SizedBox(width: 6),
                              if (injustif > 0) _SmallBadge(label: '$injustif injust.', color: AppColors.danger),
                              if (seances == 0) const Text('Aucune absence', style: TextStyle(fontSize: 12, color: AppColors.success)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (seances > 2)
                      const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _SmallBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}
