import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class RenduScreen extends ConsumerStatefulWidget {
  final String id;
  const RenduScreen({super.key, required this.id});

  @override
  ConsumerState<RenduScreen> createState() => _RenduScreenState();
}

class _RenduScreenState extends ConsumerState<RenduScreen> {
  final _reponseCtrl = TextEditingController();
  bool _fichierJoint = false;
  bool _loading = false;
  bool _rendu = false;

  // Static devoir info based on id
  final _devoir = {
    'titre': 'TP 3 — Tri rapide',
    'matiere': 'Algorithmique',
    'type': 'TP',
    'deadline': '16 Avr 2026',
    'consigne':
        'Implémentez l\'algorithme de tri rapide (QuickSort) en Python.\n\n'
        '1. Choisissez une stratégie de pivot (dernier élément, médiane, aléatoire)\n'
        '2. Analysez la complexité temporelle et spatiale\n'
        '3. Comparez avec le tri fusion (MergeSort) sur plusieurs jeux de données\n'
        '4. Rédigez un rapport de 1-2 pages avec vos observations',
    'colorIdx': 1,
  };

  Future<void> _soumettre() async {
    if (_reponseCtrl.text.trim().isEmpty && !_fichierJoint) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Veuillez ajouter une réponse ou un fichier'),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
      return;
    }
    setState(() => _loading = true);
    await Future.delayed(const Duration(seconds: 2));
    setState(() { _loading = false; _rendu = true; });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Devoir soumis avec succès !'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = AppColors.moduleColors[(_devoir['colorIdx'] as int) % AppColors.moduleColors.length];

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Rendre le devoir'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.devoirs),
        ),
      ),
      body: _rendu ? _buildSuccessState(color) : _buildFormState(color),
    );
  }

  Widget _buildSuccessState(Color color) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: AppColors.successGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
            ),
            const SizedBox(height: 24),
            const Text(
              'Devoir soumis !',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Votre rendu a été transmis à l\'enseignant.\nVous serez notifié dès la correction.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.textSecondaryColor, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.assignment_turned_in_rounded, color: color),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_devoir['titre'] as String, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimaryColor)),
                        Text(_devoir['matiere'] as String, style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.successLight, borderRadius: BorderRadius.circular(8)),
                    child: const Text('Rendu', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
                child: ElevatedButton(
                  onPressed: () => context.go(AppRoutes.devoirs),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Retour aux devoirs', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormState(Color color) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Devoir info card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withAlpha(30), color.withAlpha(10)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withAlpha(60)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
                      child: Text(_devoir['type'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                    const Spacer(),
                    const Icon(Icons.schedule_rounded, size: 14, color: AppColors.textHint),
                    const SizedBox(width: 4),
                    Text('Avant le ${_devoir['deadline']}', style: TextStyle(fontSize: 12, color: context.textHintColor)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(_devoir['titre'] as String, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: color)),
                Text(_devoir['matiere'] as String, style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Consigne
          Row(
            children: [
              Container(width: 4, height: 20, decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              Text('Consigne', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimaryColor)),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.borderColor),
            ),
            child: Text(
              _devoir['consigne'] as String,
              style: const TextStyle(fontSize: 13, height: 1.6),
            ),
          ),

          const SizedBox(height: 24),

          // Réponse
          Row(
            children: [
              Container(width: 4, height: 20, decoration: BoxDecoration(gradient: AppColors.accentGradient, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              Text('Votre réponse', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimaryColor)),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _reponseCtrl,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Rédigez votre réponse ici…',
              alignLabelWithHint: true,
            ),
          ),

          const SizedBox(height: 16),

          // Fichier joint
          GestureDetector(
            onTap: () => setState(() => _fichierJoint = !_fichierJoint),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _fichierJoint ? AppColors.primaryLight : context.surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _fichierJoint ? AppColors.primary.withAlpha(80) : context.borderColor),
              ),
              child: Row(
                children: [
                  Icon(
                    _fichierJoint ? Icons.attach_file_rounded : Icons.attach_file_outlined,
                    color: _fichierJoint ? AppColors.primary : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _fichierJoint ? 'tp_quicksort.py joint' : 'Joindre un fichier',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _fichierJoint ? AppColors.primary : context.textPrimaryColor),
                        ),
                        Text(
                          _fichierJoint ? 'Appuyez pour retirer' : 'Python, PDF, ZIP…',
                          style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                        ),
                      ],
                    ),
                  ),
                  if (_fichierJoint)
                    const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
                ],
              ),
            ),
          ),

          const SizedBox(height: 32),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _soumettre,
                icon: _loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, color: Colors.white),
                label: const Text('Soumettre le devoir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _reponseCtrl.dispose();
    super.dispose();
  }
}
