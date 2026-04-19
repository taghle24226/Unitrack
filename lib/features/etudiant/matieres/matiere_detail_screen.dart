import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class MatiereDetailScreen extends ConsumerStatefulWidget {
  final String id;
  const MatiereDetailScreen({super.key, required this.id});

  @override
  ConsumerState<MatiereDetailScreen> createState() => _MatiereDetailScreenState();
}

class _MatiereDetailScreenState extends ConsumerState<MatiereDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Static module data
  static const _modules = {
    '0': {
      'nom': 'Mathématiques',
      'enseignant': 'Dr. Bensalem Farid',
      'credits': 6,
      'coeff': 3,
      'colorIdx': 0,
      'description': 'Algèbre linéaire, analyse numérique, probabilités et statistiques appliquées à l\'informatique.',
    },
    '1': {
      'nom': 'Algorithmique',
      'enseignant': 'Dr. Hamidouche Leila',
      'credits': 5,
      'coeff': 3,
      'colorIdx': 1,
      'description': 'Structures de données avancées, algorithmes de tri et de recherche, complexité algorithmique.',
    },
    '2': {
      'nom': 'Réseaux',
      'enseignant': 'Dr. Kaci Mohamed',
      'credits': 4,
      'coeff': 2,
      'colorIdx': 2,
      'description': 'Protocoles TCP/IP, modèle OSI, routage, commutation et sécurité réseau.',
    },
    '3': {
      'nom': 'Bases de données',
      'enseignant': 'Dr. Zerrouk Amina',
      'credits': 4,
      'coeff': 2,
      'colorIdx': 3,
      'description': 'Modèle relationnel, SQL avancé, optimisation de requêtes, bases de données NoSQL.',
    },
    '4': {
      'nom': 'Systèmes d\'exploitation',
      'enseignant': 'Dr. Belhadj Omar',
      'credits': 5,
      'coeff': 3,
      'colorIdx': 4,
      'description': 'Gestion de processus, mémoire virtuelle, systèmes de fichiers, programmation système.',
    },
    '5': {
      'nom': 'Anglais technique',
      'enseignant': 'Mr. Aissaoui Sofiane',
      'credits': 2,
      'coeff': 1,
      'colorIdx': 5,
      'description': 'Communication professionnelle, rédaction de rapports techniques, présentations en anglais.',
    },
  };

  static const _cours = [
    {'titre': 'Introduction & Notions de base', 'date': '02 Mar 2026', 'duree': '2h', 'type': 'Cours'},
    {'titre': 'Structures fondamentales', 'date': '09 Mar 2026', 'duree': '2h', 'type': 'Cours'},
    {'titre': 'TD 1 — Exercices d\'application', 'date': '12 Mar 2026', 'duree': '1h30', 'type': 'TD'},
    {'titre': 'Approfondissement & Cas complexes', 'date': '16 Mar 2026', 'duree': '2h', 'type': 'Cours'},
    {'titre': 'TP 1 — Mise en pratique', 'date': '19 Mar 2026', 'duree': '2h', 'type': 'TP'},
    {'titre': 'TD 2 — Problèmes avancés', 'date': '26 Mar 2026', 'duree': '1h30', 'type': 'TD'},
    {'titre': 'TP 2 — Projet partiel', 'date': '02 Avr 2026', 'duree': '2h', 'type': 'TP'},
    {'titre': 'TP 3 — Tri rapide', 'date': '09 Avr 2026', 'duree': '2h', 'type': 'TP'},
  ];

  static const _notes = [
    {'type': 'TD', 'label': 'TD 1', 'note': 15.0, 'coeff': 1},
    {'type': 'TD', 'label': 'TD 2', 'note': 13.5, 'coeff': 1},
    {'type': 'TP', 'label': 'TP 1', 'note': 16.0, 'coeff': 1},
    {'type': 'TP', 'label': 'TP 2', 'note': 14.0, 'coeff': 1},
    {'type': 'Examen', 'label': 'Exam Mi-parcours', 'note': 12.0, 'coeff': 2},
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  double get _moyenne {
    double total = 0;
    int coeffTotal = 0;
    for (final n in _notes) {
      final coeff = n['coeff'] as int;
      total += (n['note'] as double) * coeff;
      coeffTotal += coeff;
    }
    return coeffTotal > 0 ? total / coeffTotal : 0;
  }

  @override
  Widget build(BuildContext context) {
    final module = _modules[widget.id] ?? _modules['0']!;
    final colorIdx = module['colorIdx'] as int;
    final color = AppColors.moduleColors[colorIdx % AppColors.moduleColors.length];
    final moy = _moyenne;

    return Scaffold(
      backgroundColor: context.bgColor,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
              onPressed: () => context.go(AppRoutes.matieres),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withAlpha(180)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(30),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${module['credits']} ECTS · Coeff. ${module['coeff']}',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          module['nom'] as String,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_rounded, color: Colors.white70, size: 14),
                            const SizedBox(width: 4),
                            Text(module['enseignant'] as String, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: color,
              labelColor: color,
              unselectedLabelColor: context.textSecondaryColor,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              tabs: const [
                Tab(text: 'Cours'),
                Tab(text: 'Notes'),
                Tab(text: 'Infos'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildCours(color),
            _buildNotes(color, moy),
            _buildInfos(module, color),
          ],
        ),
      ),
    );
  }

  Widget _buildCours(Color color) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _cours.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final c = _cours[i];
        final type = c['type'] as String;
        final typeColor = switch (type) {
          'TD' => AppColors.teal,
          'TP' => AppColors.secondary,
          _ => color,
        };
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: typeColor.withAlpha(40)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: typeColor.withAlpha(20), borderRadius: BorderRadius.circular(8)),
                child: Text(type, style: TextStyle(color: typeColor, fontWeight: FontWeight.w700, fontSize: 11)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c['titre'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimaryColor)),
                    Text('${c['date']} · ${c['duree']}', style: TextStyle(fontSize: 11, color: context.textSecondaryColor)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotes(Color color, double moy) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Moyenne card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color, color.withAlpha(180)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Moyenne actuelle', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    Text('${moy.toStringAsFixed(2)}/20', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 30, letterSpacing: -1)),
                    Text(
                      moy >= 16 ? 'Très Bien' : moy >= 14 ? 'Bien' : moy >= 12 ? 'Assez Bien' : moy >= 10 ? 'Passable' : 'Insuffisant',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white.withAlpha(30), shape: BoxShape.circle),
                child: const Icon(Icons.bar_chart_rounded, color: Colors.white, size: 32),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        ..._notes.map((n) {
          final note = n['note'] as double;
          final noteColor = AppColors.noteColor(note);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: noteColor.withAlpha(40)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: noteColor.withAlpha(20), borderRadius: BorderRadius.circular(8)),
                    child: Text(n['type'] as String, style: TextStyle(color: noteColor, fontWeight: FontWeight.w700, fontSize: 11)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(n['label'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimaryColor))),
                  Text('Coeff. ${n['coeff']}', style: TextStyle(fontSize: 11, color: context.textSecondaryColor)),
                  const SizedBox(width: 12),
                  Text('${note.toStringAsFixed(1)}/20', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: noteColor)),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildInfos(Map<String, Object> module, Color color) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.borderColor)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.info_outline_rounded, color: color),
                  ),
                  const SizedBox(width: 10),
                  Text('À propos de ce cours', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: context.textPrimaryColor)),
                ],
              ),
              const SizedBox(height: 14),
              Text(module['description'] as String, style: TextStyle(fontSize: 13, color: context.textSecondaryColor, height: 1.6)),
            ],
          ),
        ),

        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.borderColor)),
          child: Column(
            children: [
              _InfoRow(icon: Icons.person_rounded, label: 'Enseignant', value: module['enseignant'] as String, color: color),
              const Divider(height: 20),
              _InfoRow(icon: Icons.workspace_premium_rounded, label: 'Crédits ECTS', value: '${module['credits']} crédits', color: color),
              const Divider(height: 20),
              _InfoRow(icon: Icons.calculate_rounded, label: 'Coefficient', value: 'Coeff. ${module['coeff']}', color: color),
              const Divider(height: 20),
              _InfoRow(icon: Icons.school_rounded, label: 'Filière', value: 'RSS - L2', color: color),
            ],
          ),
        ),

        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.borderColor)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppColors.amberLight, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.event_note_rounded, color: AppColors.amber),
                  ),
                  const SizedBox(width: 10),
                  Text('Évaluation', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: context.textPrimaryColor)),
                ],
              ),
              const SizedBox(height: 14),
              _EvalRow(label: 'TD', poids: '30%', color: AppColors.teal),
              const SizedBox(height: 8),
              _EvalRow(label: 'TP', poids: '20%', color: AppColors.secondary),
              const SizedBox(height: 8),
              _EvalRow(label: 'Examen', poids: '50%', color: AppColors.accent),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color color;
  const _InfoRow({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
        const Spacer(),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimaryColor)),
      ],
    );
  }
}

class _EvalRow extends StatelessWidget {
  final String label, poids;
  final Color color;
  const _EvalRow({required this.label, required this.poids, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: TextStyle(fontSize: 13, color: context.textPrimaryColor))),
        Text(poids, style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 13)),
      ],
    );
  }
}
