import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
class PredictionScreen extends StatefulWidget {
  const PredictionScreen({super.key});

  @override
  State<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  // Notes actuelles (moyenne actuelle par matière)
  final _moyennes = {
    'Mathématiques': 14.5,
    'Algorithmique': 16.0,
    'Bases de données': 11.5,
    'Réseaux': 9.0,
    'Systèmes d\'exploitation': 13.0,
    'Anglais': 15.0,
  };

  final _coeffs = {
    'Mathématiques': 3,
    'Algorithmique': 3,
    'Bases de données': 2,
    'Réseaux': 2,
    'Systèmes d\'exploitation': 3,
    'Anglais': 1,
  };

  double get _moyenneActuelle {
    double total = 0, coeff = 0;
    for (final e in _moyennes.entries) {
      final c = _coeffs[e.key]!;
      total += e.value * c;
      coeff += c;
    }
    return coeff > 0 ? total / coeff : 0;
  }

  String get _mention {
    final m = _moyenneActuelle;
    if (m >= 16) return 'Très Bien';
    if (m >= 14) return 'Bien';
    if (m >= 12) return 'Assez Bien';
    if (m >= 10) return 'Passable';
    return 'Insuffisant';
  }

  Color get _mentionColor {
    final m = _moyenneActuelle;
    if (m >= 14) return AppColors.success;
    if (m >= 10) return AppColors.warning;
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final moy = _moyenneActuelle;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Prédiction IA'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
        actions: [
          TextButton(
            onPressed: () => context.go(AppRoutes.simulateur),
            child: const Text('Simulateur →', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Résultat principal
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_mentionColor, _mentionColor.withAlpha(180)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Icon(Icons.auto_graph_rounded, color: Colors.white, size: 36),
                  const SizedBox(height: 12),
                  const Text('Prédiction de validation', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  Text(moy.toStringAsFixed(2), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 48, letterSpacing: -2)),
                  Text('sur 20 · $_mention', style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 15)),
                  const SizedBox(height: 16),
                  // Barre de progression
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: moy / 20,
                      backgroundColor: Colors.white.withAlpha(40),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('0', style: TextStyle(color: Colors.white.withAlpha(160), fontSize: 11)),
                      Text('Seuil: 10', style: TextStyle(color: Colors.white.withAlpha(160), fontSize: 11)),
                      Text('20', style: TextStyle(color: Colors.white.withAlpha(160), fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Analyse par matière
            Row(
              children: [
                Container(width: 4, height: 20, decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 8),
                const Text('Analyse par matière', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 12),

            ..._moyennes.entries.map((e) {
              final note = e.value;
              final color = AppColors.noteColor(note);
              final idx = _moyennes.keys.toList().indexOf(e.key);
              final moduleColor = AppColors.moduleColors[idx % AppColors.moduleColors.length];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: note < 10 ? AppColors.danger.withAlpha(80) : context.borderColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10, height: 10,
                            decoration: BoxDecoration(color: moduleColor, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.key, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimaryColor))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(8)),
                            child: Text('${note.toStringAsFixed(1)}/20', style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: note / 20,
                          backgroundColor: color.withAlpha(20),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                          minHeight: 6,
                        ),
                      ),
                      if (note < 10) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.danger),
                            const SizedBox(width: 6),
                            Text(
                              'Note minimum requise pour valider: ${_noteRequise(note).toStringAsFixed(1)}/20',
                              style: const TextStyle(fontSize: 11, color: AppColors.danger, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 20),

            // Conseil
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primary.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lightbulb_rounded, color: AppColors.primary, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Conseil IA', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(
                          moy >= 10
                              ? 'Vous êtes sur la bonne voie ! Focalisez-vous sur les matières en dessous de 12 pour améliorer votre mention.'
                              : 'Attention : votre moyenne est en dessous du seuil. Consultez votre enseignant et travaillez en priorité les matières critiques.',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _noteRequise(double noteActuelle) {
    // Calcul simplifié : note exam min pour atteindre 10
    return ((10 - noteActuelle * 0.4) / 0.6).clamp(0.0, 20.0);
  }
}
