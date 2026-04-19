import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/edt_provider.dart';

class PublierEdtScreen extends ConsumerStatefulWidget {
  const PublierEdtScreen({super.key});

  @override
  ConsumerState<PublierEdtScreen> createState() => _PublierEdtScreenState();
}

class _PublierEdtScreenState extends ConsumerState<PublierEdtScreen> {
  String _filiere = 'RSS - L2';
  int _selectedDay = 0;
  bool _loading = false;
  bool _publie = false;

  static const _filieres = ['RSS - L2', 'DSI - L2', 'DWM - L2', 'CB - M1', 'IA - M1'];
  static const _jours = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven'];
  static const _joursComplets = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi'];
  static const _types = ['Cours', 'TD', 'TP'];
  static const _heures = [
    '07:30', '08:00', '08:30', '09:00', '09:30', '10:00', '10:30',
    '11:00', '11:30', '12:00', '12:30', '13:00', '13:30', '14:00',
    '14:30', '15:00', '15:30', '16:00', '16:30', '17:00', '17:30', '18:00',
  ];

  // ── Dialog : Ajouter une séance ──────────────────────────────────────────
  Future<void> _showAjouterDialog() async {
    String heure = '08:00';
    String fin = '10:00';
    String matiere = '';
    String salle = '';
    String type = 'Cours';
    int colorIdx = 0;

    final matiereCtrl = TextEditingController();
    final salleCtrl = TextEditingController();

    final colorOptions = [
      AppColors.primary,
      AppColors.success,
      AppColors.accent,
      AppColors.secondary,
      const Color(0xFF00BFA5),
      AppColors.amber,
    ];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.surfaceColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Text('Ajouter une séance',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Matière
                TextField(
                  controller: matiereCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Matière *',
                    prefixIcon: Icon(Icons.book_rounded),
                  ),
                  onChanged: (v) => matiere = v,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),

                // Salle
                TextField(
                  controller: salleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Salle *',
                    prefixIcon: Icon(Icons.room_rounded),
                  ),
                  onChanged: (v) => salle = v,
                  textCapitalization: TextCapitalization.characters,
                ),
                const SizedBox(height: 12),

                // Type
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(
                    labelText: 'Type',
                    prefixIcon: Icon(Icons.category_rounded),
                  ),
                  items: _types
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => type = v!),
                ),
                const SizedBox(height: 12),

                // Heure début
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: heure,
                        decoration: const InputDecoration(labelText: 'Début'),
                        items: _heures
                            .map((h) => DropdownMenuItem(value: h, child: Text(h)))
                            .toList(),
                        onChanged: (v) => setDialogState(() => heure = v!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: fin,
                        decoration: const InputDecoration(labelText: 'Fin'),
                        items: _heures
                            .map((h) => DropdownMenuItem(value: h, child: Text(h)))
                            .toList(),
                        onChanged: (v) => setDialogState(() => fin = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Couleur
                Text('Couleur',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textSecondaryColor)),
                const SizedBox(height: 8),
                Row(
                  children: List.generate(colorOptions.length, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setDialogState(() => colorIdx = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: colorOptions[i],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorIdx == i
                                  ? context.textPrimaryColor
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: colorIdx == i
                              ? const Icon(Icons.check_rounded,
                                  color: Colors.white, size: 14)
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Annuler',
                  style: TextStyle(color: context.textSecondaryColor)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              onPressed: () {
                final m = matiereCtrl.text.trim();
                final s = salleCtrl.text.trim();
                if (m.isEmpty || s.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Veuillez remplir la matière et la salle'),
                    backgroundColor: AppColors.danger,
                    behavior: SnackBarBehavior.floating,
                  ));
                  return;
                }
                ref.read(edtProvider.notifier).ajouterSeance(
                      _selectedDay,
                      Seance(
                        heure: heure,
                        fin: fin,
                        matiere: m,
                        salle: s,
                        type: type,
                        colorIdx: colorIdx,
                      ),
                    );
                Navigator.of(ctx).pop();
              },
              child: const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );

    matiereCtrl.dispose();
    salleCtrl.dispose();
  }

  Future<void> _publier() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(seconds: 2));
    setState(() {
      _loading = false;
      _publie = true;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text(
            'Emploi du temps publié ! Les étudiants ont été notifiés.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final edt = ref.watch(edtProvider);
    final seances = edt[_selectedDay] ?? [];

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Publier l\'EDT'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardScolarite),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Filière
                DropdownButtonFormField<String>(
                  value: _filiere,
                  decoration: const InputDecoration(
                    labelText: 'Filière concernée',
                    prefixIcon: Icon(Icons.school_rounded),
                  ),
                  items: _filieres
                      .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                      .toList(),
                  onChanged: (v) => setState(() => _filiere = v!),
                ),
                const SizedBox(height: 12),

                // Jours
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Row(
                    children: List.generate(5, (i) {
                      final selected = _selectedDay == i;
                      final count = (edt[i] ?? []).length;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedDay = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? AppColors.primaryGradient
                                  : null,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                Text(_jours[i],
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? Colors.white
                                            : context.textPrimaryColor)),
                                if (count > 0)
                                  Container(
                                    margin: const EdgeInsets.only(top: 3),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                        color: selected
                                            ? Colors.white.withAlpha(50)
                                            : AppColors.primary.withAlpha(30),
                                        borderRadius:
                                            BorderRadius.circular(8)),
                                    child: Text('$count',
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: selected
                                                ? Colors.white
                                                : AppColors.primary)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(_joursComplets[_selectedDay],
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _showAjouterDialog,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Ajouter',
                      style: TextStyle(fontSize: 13)),
                ),
              ],
            ),
          ),

          Expanded(
            child: seances.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.event_available_rounded,
                            size: 48, color: context.textHintColor),
                        const SizedBox(height: 12),
                        Text('Aucun cours ce jour',
                            style: TextStyle(
                                color: context.textSecondaryColor)),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _showAjouterDialog,
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Ajouter un créneau'),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: seances.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = seances[i];
                      final color = AppColors.moduleColors[
                          s.colorIdx % AppColors.moduleColors.length];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: color.withAlpha(50)),
                        ),
                        child: Row(
                          children: [
                            Column(
                              children: [
                                Text(s.heure,
                                    style: TextStyle(
                                        color: color,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13)),
                                Container(
                                    width: 2,
                                    height: 16,
                                    color: color.withAlpha(60),
                                    margin: const EdgeInsets.symmetric(
                                        vertical: 2)),
                                Text(s.fin,
                                    style: TextStyle(
                                        color: color.withAlpha(150),
                                        fontSize: 11)),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.matiere,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: context.textPrimaryColor)),
                                  Text('${s.salle} · ${s.type}',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: context.textSecondaryColor)),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppColors.danger, size: 20),
                              // FIX: supprime directement depuis le provider (pas une copie locale)
                              onPressed: () =>
                                  ref.read(edtProvider.notifier)
                                      .supprimerSeance(_selectedDay, i),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: _publie
                ? Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: AppColors.successLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.success.withAlpha(80))),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            color: AppColors.success),
                        SizedBox(width: 12),
                        Text('EDT publié avec succès !',
                            style: TextStyle(
                                color: AppColors.success,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  )
                : SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(12)),
                      child: ElevatedButton.icon(
                        onPressed: _loading ? null : _publier,
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.publish_rounded,
                                color: Colors.white),
                        label: const Text('Publier l\'emploi du temps',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
