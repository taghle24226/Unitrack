import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class PublierResultatsScreen extends ConsumerStatefulWidget {
  const PublierResultatsScreen({super.key});

  @override
  ConsumerState<PublierResultatsScreen> createState() => _PublierResultatsScreenState();
}

class _PublierResultatsScreenState extends ConsumerState<PublierResultatsScreen> {
  String _filiere = 'RSS - L2';
  String _semestre = 'Semestre 1';
  bool _loading = false;
  bool _publie = false;

  static const _filieres = ['RSS - L2', 'DSI - L2', 'DWM - L2', 'CB - M1', 'IA - M1'];
  static const _semestres = ['Semestre 1', 'Semestre 2'];

  static const _stats = [
    {'nom': 'Benali Sara', 'moyenne': 14.5, 'mention': 'Bien', 'statut': 'Admis'},
    {'nom': 'Cherif Karim', 'moyenne': 16.0, 'mention': 'Très Bien', 'statut': 'Admis'},
    {'nom': 'Djebbar Lina', 'moyenne': 11.5, 'mention': 'Assez Bien', 'statut': 'Admis'},
    {'nom': 'Hamdi Youcef', 'moyenne': 9.0, 'mention': 'Insuffisant', 'statut': 'Rattrapage'},
    {'nom': 'Mansouri Rima', 'moyenne': 13.0, 'mention': 'Assez Bien', 'statut': 'Admis'},
    {'nom': 'Ouali Mehdi', 'moyenne': 7.5, 'mention': 'Insuffisant', 'statut': 'Ajourné'},
  ];

  int get _admis => _stats.where((s) => s['statut'] == 'Admis').length;
  int get _rattrapage => _stats.where((s) => s['statut'] == 'Rattrapage').length;
  int get _ajourne => _stats.where((s) => s['statut'] == 'Ajourné').length;

  Future<void> _publier() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(seconds: 2));
    setState(() { _loading = false; _publie = true; });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Résultats publiés ! Les étudiants peuvent maintenant consulter leurs notes.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Publier les résultats'),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_rounded), onPressed: () => context.go(AppRoutes.dashboardScolarite)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Sélection filière/semestre
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _filiere,
                  decoration: const InputDecoration(labelText: 'Filière', prefixIcon: Icon(Icons.school_rounded)),
                  items: _filieres.map((f) => DropdownMenuItem(value: f, child: Text(f, style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: (v) => setState(() => _filiere = v!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _semestre,
                  decoration: const InputDecoration(labelText: 'Semestre'),
                  items: _semestres.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) => setState(() => _semestre = v!),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Stats globales
          Row(
            children: [
              _StatCard(label: 'Admis', count: _admis, color: AppColors.success, icon: Icons.check_circle_rounded),
              const SizedBox(width: 8),
              _StatCard(label: 'Rattrapage', count: _rattrapage, color: AppColors.warning, icon: Icons.refresh_rounded),
              const SizedBox(width: 8),
              _StatCard(label: 'Ajourné', count: _ajourne, color: AppColors.danger, icon: Icons.cancel_rounded),
            ],
          ),

          const SizedBox(height: 20),

          // Liste étudiants
          Row(
            children: [
              Container(width: 4, height: 20, decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              const Text('Récapitulatif des résultats', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),

          ..._stats.map((s) {
            final statut = s['statut'] as String;
            final moy = s['moyenne'] as double;
            final statutColor = switch (statut) {
              'Admis'     => AppColors.success,
              'Rattrapage' => AppColors.warning,
              _           => AppColors.danger,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statutColor.withAlpha(50)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: statutColor.withAlpha(20),
                      child: Text(
                        (s['nom'] as String).split(' ').map((w) => w[0]).take(2).join(),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statutColor),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['nom'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimaryColor)),
                          Text(s['mention'] as String, style: TextStyle(fontSize: 11, color: context.textSecondaryColor)),
                        ],
                      ),
                    ),
                    Text('${moy.toStringAsFixed(2)}/20', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.noteColor(moy))),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: statutColor.withAlpha(20), borderRadius: BorderRadius.circular(6)),
                      child: Text(statut, style: TextStyle(color: statutColor, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 28),

          if (_publie)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.successLight, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.success.withAlpha(80))),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: AppColors.success),
                  SizedBox(width: 12),
                  Text('Résultats publiés avec succès !', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700)),
                ],
              ),
            )
          else
            SizedBox(
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _publier,
                  icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.publish_rounded, color: Colors.white),
                  label: const Text('Publier les résultats', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  const _StatCard({required this.label, required this.count, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(color: color.withAlpha(15), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withAlpha(50))),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 20)),
            Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
