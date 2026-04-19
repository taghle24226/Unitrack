import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/edt_provider.dart';

class EdtEnseignantScreen extends ConsumerStatefulWidget {
  const EdtEnseignantScreen({super.key});

  @override
  ConsumerState<EdtEnseignantScreen> createState() => _EdtEnseignantScreenState();
}

class _EdtEnseignantScreenState extends ConsumerState<EdtEnseignantScreen> {
  int _selectedDay = DateTime.now().weekday - 1; // 0=Lundi

  static const _jours = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven'];
  static const _joursComplets = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi'];

  @override
  void initState() {
    super.initState();
    if (_selectedDay < 0 || _selectedDay > 4) _selectedDay = 0;
  }

  Color _typeColor(String type) {
    return switch (type) {
      'TD'   => AppColors.teal,
      'TP'   => AppColors.secondary,
      'Cours'=> AppColors.primary,
      _      => AppColors.primary,
    };
  }

  IconData _typeIcon(String type) {
    return switch (type) {
      'TD'   => Icons.edit_note_rounded,
      'TP'   => Icons.science_rounded,
      'Cours'=> Icons.menu_book_rounded,
      _      => Icons.school_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final edt = ref.watch(edtProvider);
    final seances = edt[_selectedDay] ?? [];

    // Compte le total de séances de la semaine
    final totalSemaine = edt.values.fold<int>(0, (s, list) => s + list.length);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Mon planning'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEnseignant),
        ),
      ),
      body: Column(
        children: [
          // Résumé semaine
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Semaine en cours — $totalSemaine séances',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'S${_getWeekNumber()}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Sélecteur de jours
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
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
                final count = (edt[i] ?? []).length;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedDay = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        gradient: selected
                            ? const LinearGradient(
                                colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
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
                          const SizedBox(height: 3),
                          if (count > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: selected ? Colors.white.withAlpha(40) : const Color(0xFF00BFA5).withAlpha(30),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : const Color(0xFF00BFA5),
                                ),
                              ),
                            )
                          else if (isToday && !selected)
                            Container(
                              width: 5, height: 5,
                              decoration: const BoxDecoration(
                                color: Color(0xFF00BFA5), shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: 14),

          // Titre du jour
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.today_rounded, size: 16, color: Color(0xFF00BFA5)),
                const SizedBox(width: 6),
                Text(
                  _joursComplets[_selectedDay],
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimaryColor),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: context.surfaceVariantColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${seances.length} séance${seances.length > 1 ? 's' : ''}',
                    style: TextStyle(fontSize: 12, color: context.textSecondaryColor, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Liste des séances
          Expanded(
            child: seances.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.event_available_rounded, size: 52, color: context.textHintColor),
                        const SizedBox(height: 14),
                        Text(
                          'Pas de cours ce jour',
                          style: TextStyle(color: context.textSecondaryColor, fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Profitez de votre journée libre !',
                          style: TextStyle(color: context.textHintColor, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: seances.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final s = seances[i];
                      final moduleColor = AppColors.moduleColors[s.colorIdx % AppColors.moduleColors.length];
                      final typeColor = _typeColor(s.type);

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: moduleColor.withAlpha(50)),
                        ),
                        child: Row(
                          children: [
                            // Heure column
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  s.heure,
                                  style: TextStyle(color: moduleColor, fontWeight: FontWeight.w800, fontSize: 14),
                                ),
                                Container(
                                  width: 2, height: 18,
                                  color: moduleColor.withAlpha(80),
                                  margin: const EdgeInsets.symmetric(vertical: 3),
                                ),
                                Text(
                                  s.fin,
                                  style: TextStyle(color: moduleColor.withAlpha(150), fontSize: 11),
                                ),
                              ],
                            ),
                            const SizedBox(width: 14),

                            // Info column
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.matiere,
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimaryColor),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.room_rounded, size: 12, color: context.textHintColor),
                                      const SizedBox(width: 3),
                                      Text(
                                        s.salle,
                                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                                      ),
                                      const SizedBox(width: 10),
                                      Icon(_typeIcon(s.type), size: 12, color: typeColor),
                                      const SizedBox(width: 3),
                                      Text(
                                        s.type,
                                        style: TextStyle(fontSize: 12, color: typeColor, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Actions rapides
                            if (s.type == 'TD' || s.type == 'TP')
                              PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert_rounded, color: context.textHintColor, size: 20),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                onSelected: (val) {
                                  if (val == 'absences') {
                                    context.go('/enseignant/absences/${s.matiere.toLowerCase().replaceAll(' ', '_')}');
                                  } else if (val == 'notes') {
                                    context.go('/enseignant/notes/${s.matiere.toLowerCase().replaceAll(' ', '_')}');
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'absences',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.how_to_reg_rounded, size: 18, color: AppColors.danger),
                                        const SizedBox(width: 10),
                                        Text('Saisir absences', style: TextStyle(color: context.textPrimaryColor, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'notes',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.edit_note_rounded, size: 18, color: AppColors.primary),
                                        const SizedBox(width: 10),
                                        Text('Saisir notes', style: TextStyle(color: context.textPrimaryColor, fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: moduleColor.withAlpha(20),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  s.type,
                                  style: TextStyle(color: moduleColor, fontWeight: FontWeight.w700, fontSize: 12),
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

  int _getWeekNumber() {
    final now = DateTime.now();
    final startOfYear = DateTime(now.year, 1, 1);
    final diff = now.difference(startOfYear);
    return (diff.inDays / 7).ceil();
  }
}
