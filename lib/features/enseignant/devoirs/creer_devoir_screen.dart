import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class CreerDevoirScreen extends ConsumerStatefulWidget {
  const CreerDevoirScreen({super.key});

  @override
  ConsumerState<CreerDevoirScreen> createState() => _CreerDevoirScreenState();
}

class _CreerDevoirScreenState extends ConsumerState<CreerDevoirScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _consigneCtrl = TextEditingController();
  String _matiere = 'Algorithmique';
  String _typeNote = 'tp';
  DateTime _deadline = DateTime.now().add(const Duration(days: 7));
  bool _loading = false;

  static const _matieres = ['Algorithmique', 'Bases de données', 'Réseaux', 'Mathématiques', 'SE', 'Anglais'];
  static const _types = {'td': 'TD — Travaux Dirigés', 'tp': 'TP — Travaux Pratiques', 'examen': 'Examen'};

  Future<void> _publier() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _loading = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Devoir publié avec succès !'),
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
        title: const Text('Créer un devoir'),
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.go(AppRoutes.dashboardEnseignant)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Label('Matière'),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _matiere,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.book_rounded)),
              items: _matieres.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
              onChanged: (v) => setState(() => _matiere = v!),
            ),
            const SizedBox(height: 16),

            _Label('Titre du devoir'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titreCtrl,
              decoration: const InputDecoration(hintText: 'Ex: TP 3 — Tri rapide', prefixIcon: Icon(Icons.assignment_rounded)),
              validator: (v) => v!.isEmpty ? 'Requis' : null,
            ),
            const SizedBox(height: 16),

            _Label('Type de note'),
            const SizedBox(height: 8),
            ..._types.entries.map((e) => RadioListTile<String>(
              title: Text(e.value, style: const TextStyle(fontSize: 14)),
              value: e.key,
              groupValue: _typeNote,
              fillColor: WidgetStateProperty.all(AppColors.primary),
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              onChanged: (v) => setState(() => _typeNote = v!),
            )),
            const SizedBox(height: 16),

            _Label('Date limite de rendu'),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _deadline,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 180)),
                  builder: (ctx, child) => Theme(
                    data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: AppColors.primary)),
                    child: child!,
                  ),
                );
                if (date != null) setState(() => _deadline = date);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, color: AppColors.primary, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      '${_deadline.day.toString().padLeft(2,'0')}/${_deadline.month.toString().padLeft(2,'0')}/${_deadline.year}',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: context.textPrimaryColor),
                    ),
                    const Spacer(),
                    const Icon(Icons.edit_rounded, size: 16, color: AppColors.textHint),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            _Label('Consigne'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _consigneCtrl,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'Décrivez le travail à effectuer…',
                alignLabelWithHint: true,
              ),
              validator: (v) => v!.isEmpty ? 'Requis' : null,
            ),
            const SizedBox(height: 16),

            GestureDetector(
              onTap: () {},
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: context.surfaceColor, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.borderColor)),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.upload_file_rounded, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Joindre un fichier consigne', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            SizedBox(
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.accentGradient, borderRadius: BorderRadius.circular(12)),
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _publier,
                  icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded, color: Colors.white),
                  label: const Text('Publier le devoir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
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
  void dispose() { _titreCtrl.dispose(); _consigneCtrl.dispose(); super.dispose(); }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondaryColor));
}
