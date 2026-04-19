import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class ConfigCalculScreen extends ConsumerStatefulWidget {
  const ConfigCalculScreen({super.key});

  @override
  ConsumerState<ConfigCalculScreen> createState() => _ConfigCalculScreenState();
}

class _ConfigCalculScreenState extends ConsumerState<ConfigCalculScreen> {
  double _poidsTD = 0.3;
  double _poidsTP = 0.2;
  double _poidsExam = 0.5;
  double _seuilMatiere = 8.0;
  double _seuilModule = 10.0;
  double _seuilSemestre = 10.0;
  bool _saving = false;

  double get _totalPoids => _poidsTD + _poidsTP + _poidsExam;

  Future<void> _sauvegarder() async {
    if ((_totalPoids - 1.0).abs() > 0.01) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('La somme des poids doit être égale à 1.0'),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }
    setState(() => _saving = true);
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _saving = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Configuration sauvegardée !'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final valide = (_totalPoids - 1.0).abs() <= 0.01;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Configuration du calcul'),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_rounded), onPressed: () => context.go(AppRoutes.dashboardScolarite)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Poids des évaluations
          _SectionCard(
            title: 'Poids des évaluations',
            icon: Icons.pie_chart_rounded,
            color: AppColors.primary,
            child: Column(
              children: [
                // Barre visuelle
                Container(
                  height: 12,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      Flexible(flex: (_poidsTD * 100).round(), child: Container(color: AppColors.primary)),
                      Flexible(flex: (_poidsTP * 100).round(), child: Container(color: AppColors.success)),
                      Flexible(flex: (_poidsExam * 100).round(), child: Container(color: AppColors.accent)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _PoidsBadge(label: 'TD', value: _poidsTD, color: AppColors.primary),
                    _PoidsBadge(label: 'TP', value: _poidsTP, color: AppColors.success),
                    _PoidsBadge(label: 'Exam', value: _poidsExam, color: AppColors.accent),
                    _PoidsBadge(label: 'Total', value: _totalPoids, color: valide ? AppColors.success : AppColors.danger),
                  ],
                ),
                const SizedBox(height: 16),
                _SliderRow(label: 'Poids TD', value: _poidsTD, color: AppColors.primary, onChanged: (v) => setState(() => _poidsTD = v)),
                _SliderRow(label: 'Poids TP', value: _poidsTP, color: AppColors.success, onChanged: (v) => setState(() => _poidsTP = v)),
                _SliderRow(label: 'Poids Examen', value: _poidsExam, color: AppColors.accent, onChanged: (v) => setState(() => _poidsExam = v)),
                if (!valide)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: const [
                        Icon(Icons.warning_rounded, color: AppColors.danger, size: 14),
                        SizedBox(width: 6),
                        Text('La somme doit être 1.0', style: TextStyle(color: AppColors.danger, fontSize: 12)),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Seuils de validation
          _SectionCard(
            title: 'Seuils de validation',
            icon: Icons.tune_rounded,
            color: AppColors.secondary,
            child: Column(
              children: [
                _SliderRow(label: 'Seuil matière', value: _seuilMatiere, color: AppColors.secondary, min: 0, max: 20, onChanged: (v) => setState(() => _seuilMatiere = v), divisions: 40),
                _SliderRow(label: 'Seuil module', value: _seuilModule, color: AppColors.secondary, min: 0, max: 20, onChanged: (v) => setState(() => _seuilModule = v), divisions: 40),
                _SliderRow(label: 'Seuil semestre', value: _seuilSemestre, color: AppColors.secondary, min: 0, max: 20, onChanged: (v) => setState(() => _seuilSemestre = v), divisions: 40),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Mentions
          _SectionCard(
            title: 'Barème des mentions',
            icon: Icons.stars_rounded,
            color: AppColors.amber,
            child: Column(
              children: [
                _MentionRow(mention: 'Très Bien', min: 16, max: 20, color: AppColors.success),
                _MentionRow(mention: 'Bien', min: 14, max: 16, color: AppColors.teal),
                _MentionRow(mention: 'Assez Bien', min: 12, max: 14, color: AppColors.primary),
                _MentionRow(mention: 'Passable', min: 10, max: 12, color: AppColors.warning),
                _MentionRow(mention: 'Insuffisant', min: 0, max: 10, color: AppColors.danger),
              ],
            ),
          ),

          const SizedBox(height: 28),

          SizedBox(
            height: 50,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: valide ? AppColors.primaryGradient : LinearGradient(colors: [context.borderColor, context.borderColor]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ElevatedButton.icon(
                onPressed: _saving || !valide ? null : _sauvegarder,
                icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded, color: Colors.white),
                label: const Text('Sauvegarder la configuration', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Widget child;
  const _SectionCard({required this.title, required this.icon, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.borderColor)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(8)), child: Icon(icon, color: color, size: 16)),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimaryColor)),
          ]),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;
  final int divisions;
  const _SliderRow({required this.label, required this.value, required this.color, required this.onChanged, this.min = 0, this.max = 1, this.divisions = 10});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(activeTrackColor: color, inactiveTrackColor: color.withAlpha(30), thumbColor: color, overlayColor: color.withAlpha(20), trackHeight: 4, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7)),
            child: Slider(value: value, min: min, max: max, divisions: divisions, onChanged: onChanged),
          ),
        ),
        SizedBox(width: 38, child: Text(max <= 1 ? value.toStringAsFixed(1) : value.toStringAsFixed(0), textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, color: color))),
      ],
    );
  }
}

class _PoidsBadge extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _PoidsBadge({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: context.textSecondaryColor)),
        Text(value.toStringAsFixed(1), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color)),
      ],
    );
  }
}

class _MentionRow extends StatelessWidget {
  final String mention;
  final double min, max;
  final Color color;
  const _MentionRow({required this.mention, required this.min, required this.max, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(child: Text(mention, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: context.textPrimaryColor))),
          Text('${min.toStringAsFixed(0)} – ${max.toStringAsFixed(0)}/20', style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
