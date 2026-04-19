import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class CorrigerRenduScreen extends ConsumerStatefulWidget {
  final String renduId;
  const CorrigerRenduScreen({super.key, required this.renduId});

  @override
  ConsumerState<CorrigerRenduScreen> createState() => _CorrigerRenduScreenState();
}

class _CorrigerRenduScreenState extends ConsumerState<CorrigerRenduScreen> {
  final _noteCtrl = TextEditingController();
  final _feedbackCtrl = TextEditingController();
  bool _saving = false;
  double? _note;

  Future<void> _valider() async {
    final n = double.tryParse(_noteCtrl.text);
    if (n == null || n < 0 || n > 20) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Entrez une note entre 0 et 20'),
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
        content: const Text('Rendu corrigé et note enregistrée !'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      context.go(AppRoutes.dashboardEnseignant);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Corriger le rendu'),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_rounded), onPressed: () => context.go(AppRoutes.dashboardEnseignant)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info étudiant
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.borderColor)),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primaryLight,
                    child: const Text('BS', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Benali Sara', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Text('TP 3 — Tri rapide · Algorithmique', style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.schedule_rounded, size: 12, color: AppColors.textHint),
                            const SizedBox(width: 4),
                            Text('Rendu le 15 Avr 2026 à 14:32', style: TextStyle(fontSize: 11, color: context.textHintColor)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.amberLight, borderRadius: BorderRadius.circular(8)),
                    child: const Text('À corriger', style: TextStyle(color: AppColors.amber, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Contenu du rendu
            const Text('Travail rendu', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rapport de TP — Algorithme de tri rapide\n\n'
                    'J\'ai implémenté l\'algorithme QuickSort en Python. '
                    'Le pivot est choisi comme le dernier élément du tableau. '
                    'La complexité moyenne est O(n log n) et O(n²) dans le pire cas.\n\n'
                    'Voici mon implémentation:\n'
                    'def quicksort(arr):\n'
                    '    if len(arr) <= 1:\n'
                    '        return arr\n'
                    '    pivot = arr[-1]\n'
                    '    ...',
                    style: TextStyle(fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () {},
                    child: Row(
                      children: [
                        const Icon(Icons.attach_file_rounded, size: 16, color: AppColors.primary),
                        const SizedBox(width: 6),
                        const Text('tp_quicksort_benali.py', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Note
            const Text('Note sur 20', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _noteCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (v) => setState(() => _note = double.tryParse(v)),
                    decoration: InputDecoration(
                      hintText: 'Ex: 15.5',
                      prefixIcon: const Icon(Icons.grade_rounded),
                      suffixText: '/20',
                      filled: true,
                      fillColor: _note != null ? AppColors.noteColor(_note!).withAlpha(15) : null,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                if (_note != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.noteColor(_note!).withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.noteColor(_note!).withAlpha(80)),
                    ),
                    child: Text(
                      _note!.toStringAsFixed(1),
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: AppColors.noteColor(_note!)),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 20),

            // Feedback
            const Text('Commentaire / Feedback', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: _feedbackCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Laissez un feedback détaillé à l\'étudiant…',
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _valider,
                  icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_circle_rounded, color: Colors.white),
                  label: const Text('Valider la correction', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() { _noteCtrl.dispose(); _feedbackCtrl.dispose(); super.dispose(); }
}
