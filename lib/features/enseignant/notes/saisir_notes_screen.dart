import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class SaisirNotesScreen extends ConsumerStatefulWidget {
  final String matiereId;
  const SaisirNotesScreen({super.key, required this.matiereId});

  @override
  ConsumerState<SaisirNotesScreen> createState() => _SaisirNotesScreenState();
}

class _SaisirNotesScreenState extends ConsumerState<SaisirNotesScreen> {
  String _typeNote = 'td';
  bool _saving = false;

  final _etudiants = [
    {'nom': 'Benali Sara', 'etudiantId': 'e1'},
    {'nom': 'Cherif Karim', 'etudiantId': 'e2'},
    {'nom': 'Djebbar Lina', 'etudiantId': 'e3'},
    {'nom': 'Hamdi Youcef', 'etudiantId': 'e4'},
    {'nom': 'Mansouri Rima', 'etudiantId': 'e5'},
    {'nom': 'Ouali Mehdi', 'etudiantId': 'e6'},
  ];

  late List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(_etudiants.length, (_) => TextEditingController());
  }

  Future<void> _enregistrer() async {
    setState(() => _saving = true);
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _saving = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Notes enregistrées avec succès !'),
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
        title: const Text('Saisir les notes'),
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_rounded), onPressed: () => context.go(AppRoutes.dashboardEnseignant)),
      ),
      body: Column(
        children: [
          // Type de note
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Type de note', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondaryColor)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _TypeBtn(label: 'TD', selected: _typeNote == 'td', onTap: () => setState(() => _typeNote = 'td'), color: AppColors.primary),
                    const SizedBox(width: 8),
                    _TypeBtn(label: 'TP', selected: _typeNote == 'tp', onTap: () => setState(() => _typeNote = 'tp'), color: AppColors.success),
                    const SizedBox(width: 8),
                    _TypeBtn(label: 'Examen', selected: _typeNote == 'exam', onTap: () => setState(() => _typeNote = 'exam'), color: AppColors.accent),
                  ],
                ),
              ],
            ),
          ),

          // En-tête liste
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: Text('Étudiant', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                Container(
                  width: 90,
                  child: Text('Note /20', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Liste étudiants
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _etudiants.length,
              itemBuilder: (context, i) {
                final e = _etudiants[i];
                final ctrl = _controllers[i];
                final noteText = ctrl.text;
                double? note = double.tryParse(noteText);
                Color borderColor = context.borderColor;
                if (note != null) {
                  borderColor = AppColors.noteColor(note).withAlpha(120);
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primaryLight,
                        child: Text(
                          (e['nom'] as String).split(' ').map((w) => w[0]).take(2).join(),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(e['nom'] as String, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: context.textPrimaryColor))),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: ctrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: '—',
                            hintStyle: const TextStyle(color: AppColors.textHint),
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            filled: true,
                            fillColor: note != null ? AppColors.noteColor(note).withAlpha(15) : context.surfaceVariantColor,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: note != null ? AppColors.noteColor(note) : context.textPrimaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Bouton enregistrer
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(12)),
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _enregistrer,
                  icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded, color: Colors.white),
                  label: const Text('Enregistrer les notes', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() { for (final c in _controllers) c.dispose(); super.dispose(); }
}

class _TypeBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;
  const _TypeBtn({required this.label, required this.selected, required this.onTap, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? color.withAlpha(20) : context.surfaceColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? color : context.borderColor, width: selected ? 1.5 : 1),
          ),
          child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? color : context.textSecondaryColor)),
        ),
      ),
    );
  }
}
