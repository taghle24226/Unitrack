import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  static const _notes = [
    {'matiere': 'Mathématiques', 'code': 'MATH', 'note': 14.5, 'coeff': 6, 'colorIdx': 0},
    {'matiere': 'Algorithmique', 'code': 'ALGO', 'note': 16.0, 'coeff': 5, 'colorIdx': 1},
    {'matiere': 'Bases de données', 'code': 'BDD', 'note': 11.5, 'coeff': 4, 'colorIdx': 2},
    {'matiere': 'Réseaux', 'code': 'RES', 'note': 9.0, 'coeff': 4, 'colorIdx': 3},
    {'matiere': 'Systèmes d\'exploitation', 'code': 'SE', 'note': 13.0, 'coeff': 5, 'colorIdx': 4},
    {'matiere': 'Anglais technique', 'code': 'ANG', 'note': 15.0, 'coeff': 2, 'colorIdx': 5},
  ];

  double get _moyenne {
    double total = 0, coeffTotal = 0;
    for (final n in _notes) {
      total += (n['note'] as double) * (n['coeff'] as int);
      coeffTotal += n['coeff'] as int;
    }
    return coeffTotal > 0 ? total / coeffTotal : 0;
  }

  @override
  Widget build(BuildContext context) {
    final moy = _moyenne;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Mes notes'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
      ),
      body: Column(
        children: [
          // Carte moyenne générale
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Moyenne générale', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        '${moy.toStringAsFixed(2)} / 20',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 28, letterSpacing: -1),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      moy >= 10 ? Icons.check_circle_rounded : Icons.warning_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Liste des notes
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _notes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final n = _notes[i];
                final color = AppColors.moduleColors[n['colorIdx'] as int];
                final note = n['note'] as double;
                final noteColor = AppColors.noteColor(note);
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderColor),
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
                            (n['code'] as String).length >= 3 ? (n['code'] as String).substring(0, 3) : (n['code'] as String),
                            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n['matiere'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: context.textPrimaryColor)),
                            Text('Coeff. ${n['coeff']}', style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: noteColor.withAlpha(20),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${note.toStringAsFixed(1)}/20',
                          style: TextStyle(color: noteColor, fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
