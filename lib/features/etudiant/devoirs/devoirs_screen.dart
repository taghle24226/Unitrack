import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class DevoirsScreen extends StatelessWidget {
  const DevoirsScreen({super.key});

  static final _devoirs = [
    {'titre': 'TP Algorithmes de tri', 'matiere': 'Algorithmique', 'deadline': '20 Avr 2026', 'rendu': false, 'urgent': true, 'colorIdx': 1},
    {'titre': 'Rapport BD relationnelle', 'matiere': 'Bases de données', 'deadline': '25 Avr 2026', 'rendu': false, 'urgent': false, 'colorIdx': 2},
    {'titre': 'Exercices réseaux Ch.3', 'matiere': 'Réseaux', 'deadline': '15 Avr 2026', 'rendu': true, 'urgent': false, 'colorIdx': 3},
    {'titre': 'Mini-projet Maths', 'matiere': 'Mathématiques', 'deadline': '30 Avr 2026', 'rendu': false, 'urgent': false, 'colorIdx': 0},
    {'titre': 'Résumé cours SE', 'matiere': 'Systèmes d\'exploitation', 'deadline': '10 Avr 2026', 'rendu': true, 'urgent': false, 'colorIdx': 4},
  ];

  @override
  Widget build(BuildContext context) {
    final enCours = _devoirs.where((d) => !(d['rendu'] as bool)).toList();
    final rendus = _devoirs.where((d) => d['rendu'] as bool).toList();

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Devoirs'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Stats rapides
          Row(
            children: [
              _StatPill(label: 'À rendre', count: enCours.length, color: AppColors.accent),
              const SizedBox(width: 10),
              _StatPill(label: 'Rendus', count: rendus.length, color: AppColors.success),
              const SizedBox(width: 10),
              _StatPill(
                label: 'Urgents',
                count: enCours.where((d) => d['urgent'] as bool).length,
                color: AppColors.danger,
              ),
            ],
          ),
          const SizedBox(height: 20),

          if (enCours.isNotEmpty) ...[
            _SectionHeader(title: 'À rendre', count: enCours.length),
            const SizedBox(height: 10),
            ...enCours.map((d) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _DevoirCard(devoir: d),
            )),
            const SizedBox(height: 8),
          ],

          if (rendus.isNotEmpty) ...[
            _SectionHeader(title: 'Déjà rendus', count: rendus.length),
            const SizedBox(height: 10),
            ...rendus.map((d) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _DevoirCard(devoir: d),
            )),
          ],
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _StatPill({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(50)),
        ),
        child: Column(
          children: [
            Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 22)),
            Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimaryColor)),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: context.surfaceVariantColor, borderRadius: BorderRadius.circular(20)),
          child: Text('$count', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textSecondaryColor)),
        ),
      ],
    );
  }
}

class _DevoirCard extends StatelessWidget {
  final Map<String, dynamic> devoir;
  const _DevoirCard({required this.devoir});

  @override
  Widget build(BuildContext context) {
    final rendu = devoir['rendu'] as bool;
    final urgent = devoir['urgent'] as bool;
    final color = AppColors.moduleColors[devoir['colorIdx'] as int];

    return GestureDetector(
      onTap: rendu ? null : () => context.go('/etudiant/devoirs/1/rendu'),
      child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: urgent && !rendu ? AppColors.danger.withAlpha(80) : context.borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: rendu ? AppColors.success.withAlpha(20) : color.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              rendu ? Icons.check_circle_rounded : Icons.assignment_rounded,
              color: rendu ? AppColors.success : color,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        devoir['titre'] as String,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: rendu ? context.textSecondaryColor : context.textPrimaryColor,
                          decoration: rendu ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (urgent && !rendu)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.dangerLight, borderRadius: BorderRadius.circular(6)),
                        child: const Text('Urgent', style: TextStyle(color: AppColors.danger, fontSize: 10, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(devoir['matiere'] as String, style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, size: 11, color: AppColors.textHint),
                    const SizedBox(width: 4),
                    Text(
                      devoir['deadline'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        color: urgent && !rendu ? AppColors.danger : context.textHintColor,
                        fontWeight: urgent && !rendu ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!rendu)
            const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
        ],
      ),
    ),
    );
  }
}
