import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/edt_provider.dart';

class EdtScreen extends ConsumerStatefulWidget {
  const EdtScreen({super.key});

  @override
  ConsumerState<EdtScreen> createState() => _EdtScreenState();
}

class _EdtScreenState extends ConsumerState<EdtScreen> {
  int _selectedDay = DateTime.now().weekday - 1; // 0=Lundi, clamp à 0-4

  static const _jours = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven'];
  static const _joursComplets = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi'];

  @override
  void initState() {
    super.initState();
    // Si on est le week-end, afficher Lundi
    if (_selectedDay < 0 || _selectedDay > 4) _selectedDay = 0;
  }

  @override
  Widget build(BuildContext context) {
    final edt = ref.watch(edtProvider);
    final seances = edt[_selectedDay] ?? [];

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Emploi du temps'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
      ),
      body: Column(
        children: [
          // Sélecteur de jours
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.borderColor),
            ),
            child: Row(
              children: List.generate(5, (i) {
                final selected = _selectedDay == i;
                final isToday = i == DateTime.now().weekday - 1;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedDay = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        gradient: selected ? AppColors.primaryGradient : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Text(
                            _jours[i],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : context.textPrimaryColor,
                            ),
                          ),
                          if (isToday && !selected)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.only(top: 3),
                              decoration: const BoxDecoration(
                                  color: AppColors.primary, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Titre du jour
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded,
                    size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  _joursComplets[_selectedDay],
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: context.surfaceVariantColor,
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    '${seances.length} cours',
                    style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondaryColor,
                        fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Séances
          Expanded(
            child: seances.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.event_available_rounded,
                            size: 48, color: context.textHintColor),
                        const SizedBox(height: 12),
                        Text('Pas de cours ce jour',
                            style: TextStyle(
                                color: context.textSecondaryColor,
                                fontSize: 15)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: seances.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final s = seances[i];
                      final color =
                          AppColors.moduleColors[s.colorIdx % AppColors.moduleColors.length];
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: color.withAlpha(50)),
                        ),
                        child: Row(
                          children: [
                            // Heure
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(s.heure,
                                    style: TextStyle(
                                        color: color,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14)),
                                Container(
                                    width: 2,
                                    height: 20,
                                    color: color.withAlpha(80),
                                    margin: const EdgeInsets.symmetric(
                                        vertical: 3)),
                                Text(s.fin,
                                    style: TextStyle(
                                        color: color.withAlpha(150),
                                        fontSize: 12)),
                              ],
                            ),
                            const SizedBox(width: 14),
                            // Info
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.matiere,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: context.textPrimaryColor)),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.room_rounded,
                                          size: 13,
                                          color: context.textHintColor),
                                      const SizedBox(width: 3),
                                      Text(s.salle,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color:
                                                  context.textSecondaryColor)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            // Type badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: color.withAlpha(20),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(s.type,
                                  style: TextStyle(
                                      color: color,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12)),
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
