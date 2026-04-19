import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  String _filtre = 'Tous';

  static final _salles = [
    {'id': '1', 'nom': 'Promo L2 RSS', 'type': 'promo', 'dernierMsg': 'Prof: Le cours de demain est annulé', 'heure': '10:42', 'nonLus': 3, 'icon': Icons.group_rounded},
    {'id': '2', 'nom': 'Algorithmique – TD', 'type': 'matiere', 'dernierMsg': 'Quelqu\'un a le corrigé de l\'exo 4 ?', 'heure': '09:15', 'nonLus': 0, 'icon': Icons.book_rounded},
    {'id': '3', 'nom': 'Groupe révision BDD', 'type': 'revision', 'dernierMsg': 'On se retrouve à 14h en salle B', 'heure': 'Hier', 'nonLus': 1, 'icon': Icons.people_rounded},
    {'id': '4', 'nom': 'Réseaux – Cours', 'type': 'matiere', 'dernierMsg': 'Le TP est reporté à jeudi', 'heure': 'Hier', 'nonLus': 0, 'icon': Icons.wifi_rounded},
    {'id': '5', 'nom': 'Groupe projet SE', 'type': 'revision', 'dernierMsg': 'Moi: J\'ai push les modifications', 'heure': 'Lun', 'nonLus': 0, 'icon': Icons.code_rounded},
  ];

  List<Map<String, dynamic>> get _sallesFiltrees {
    if (_filtre == 'Tous') return _salles;
    final map = {'Promo': 'promo', 'Matières': 'matiere', 'Révision': 'revision'};
    return _salles.where((s) => s['type'] == map[_filtre]).toList();
  }

  Color _colorForType(String type) => switch (type) {
    'promo'    => AppColors.primary,
    'matiere'  => AppColors.success,
    'revision' => AppColors.secondary,
    _          => AppColors.primary,
  };

  @override
  Widget build(BuildContext context) {
    final salles = _sallesFiltrees;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Messages'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.search_rounded), onPressed: () {}),
        ],
      ),
      body: Column(
        children: [
          // Filtres
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: ['Tous', 'Promo', 'Matières', 'Révision'].map((label) {
                final selected = _filtre == label;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _filtre = label),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: selected ? AppColors.primaryGradient : null,
                        color: selected ? null : context.surfaceColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: selected ? Colors.transparent : context.borderColor),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected ? Colors.white : context.textSecondaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // Liste
          Expanded(
            child: salles.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, size: 48, color: AppColors.textHint),
                        const SizedBox(height: 12),
                        Text('Aucune conversation dans "$_filtre"',
                            style: TextStyle(color: context.textSecondaryColor)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: salles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = salles[i];
                      final nonLus = s['nonLus'] as int;
                      final color = _colorForType(s['type'] as String);
                      return GestureDetector(
                        onTap: () => context.go('/chat/${s['id']}'),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: context.surfaceColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: nonLus > 0 ? color.withAlpha(80) : context.borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [color, color.withAlpha(180)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(s['icon'] as IconData, color: Colors.white, size: 22),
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
                                            s['nom'] as String,
                                            style: TextStyle(
                                              fontWeight: nonLus > 0 ? FontWeight.w700 : FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          s['heure'] as String,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: nonLus > 0 ? color : AppColors.textHint,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            s['dernierMsg'] as String,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: nonLus > 0 ? context.textPrimaryColor : context.textSecondaryColor,
                                              fontWeight: nonLus > 0 ? FontWeight.w500 : FontWeight.normal,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (nonLus > 0)
                                          Container(
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                            child: Center(
                                              child: Text(
                                                '$nonLus',
                                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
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
