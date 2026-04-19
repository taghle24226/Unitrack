import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class CreerCoursScreen extends ConsumerStatefulWidget {
  const CreerCoursScreen({super.key});

  @override
  ConsumerState<CreerCoursScreen> createState() => _CreerCoursScreenState();
}

class _CreerCoursScreenState extends ConsumerState<CreerCoursScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _contenuCtrl = TextEditingController();
  String _matiere = 'Algorithmique';
  String _statut = 'brouillon';
  bool _loading = false;

  static const _matieres = ['Algorithmique', 'Bases de données', 'Réseaux', 'Mathématiques', 'SE', 'Anglais'];

  Future<void> _sauvegarder() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _loading = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_statut == 'publie' ? 'Cours publié avec succès !' : 'Brouillon sauvegardé.'),
          backgroundColor: _statut == 'publie' ? AppColors.success : AppColors.textSecondary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      context.go(AppRoutes.dashboardEnseignant);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Créer un cours'),
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.go(AppRoutes.dashboardEnseignant)),
        actions: [
          TextButton(
            onPressed: _loading ? null : () { setState(() => _statut = 'brouillon'); _sauvegarder(); },
            child: Text('Brouillon', style: TextStyle(color: context.textSecondaryColor)),
          ),
        ],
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
            _Label('Titre du cours'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titreCtrl,
              decoration: const InputDecoration(hintText: 'Ex: Chapitre 3 — Les arbres binaires', prefixIcon: Icon(Icons.title_rounded)),
              validator: (v) => v!.isEmpty ? 'Le titre est requis' : null,
            ),
            const SizedBox(height: 16),
            _Label('Contenu du cours'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _contenuCtrl,
              maxLines: 10,
              decoration: const InputDecoration(
                hintText: 'Rédigez le contenu du cours ici…\n\nVous pouvez utiliser Markdown pour la mise en forme.',
                alignLabelWithHint: true,
                prefixIcon: Padding(padding: EdgeInsets.only(bottom: 140), child: Icon(Icons.edit_note_rounded)),
              ),
              validator: (v) => v!.isEmpty ? 'Le contenu est requis' : null,
            ),
            const SizedBox(height: 16),

            // Joindre un fichier
            _Label('Fichiers joints (optionnel)'),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () {},
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.borderColor, style: BorderStyle.solid),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.upload_file_rounded, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text('Ajouter un fichier PDF ou image', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 28),

            // Bouton publier
            SizedBox(
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.successGradient, borderRadius: BorderRadius.circular(12)),
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : () { setState(() => _statut = 'publie'); _sauvegarder(); },
                  icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.publish_rounded, color: Colors.white),
                  label: const Text('Publier le cours', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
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
  void dispose() { _titreCtrl.dispose(); _contenuCtrl.dispose(); super.dispose(); }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textSecondaryColor));
}
