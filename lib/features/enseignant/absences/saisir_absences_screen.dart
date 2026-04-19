import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/edt_provider.dart';

class SaisirAbsencesScreen extends ConsumerStatefulWidget {
  final String matiereId;
  const SaisirAbsencesScreen({super.key, required this.matiereId});

  @override
  ConsumerState<SaisirAbsencesScreen> createState() => _SaisirAbsencesScreenState();
}

class _SaisirAbsencesScreenState extends ConsumerState<SaisirAbsencesScreen> {
  // ── Matières avec TD/TP disponibles (tirées du EDT) ────────────────────────
  static const _matieresTdTp = [
    {'nom': 'Algorithmique',           'code': 'ALG', 'colorIdx': 1},
    {'nom': 'Bases de données',        'code': 'BDD', 'colorIdx': 2},
    {'nom': 'Réseaux',                 'code': 'RES', 'colorIdx': 3},
    {'nom': 'Systèmes d\'exploitation','code': 'SE',  'colorIdx': 4},
    {'nom': 'Mathématiques',           'code': 'MAT', 'colorIdx': 0},
  ];

  // ── Séances TD/TP disponibles par matière ──────────────────────────────────
  static const _seancesTdTp = {
    'Algorithmique': [
      {'date': '2026-04-07', 'label': 'Lundi 07 Avr — TD1 (10:30–12:30)', 'type': 'TD', 'salle': 'B203'},
      {'date': '2026-03-24', 'label': 'Mardi 24 Mar — TD2 (10:30–12:30)', 'type': 'TD', 'salle': 'B203'},
    ],
    'Bases de données': [
      {'date': '2026-04-08', 'label': 'Mardi 08 Avr — TP1 (08:00–10:00)', 'type': 'TP', 'salle': 'Lab1'},
      {'date': '2026-04-01', 'label': 'Mardi 01 Avr — TP2 (08:00–10:00)', 'type': 'TP', 'salle': 'Lab1'},
    ],
    'Réseaux': [
      {'date': '2026-04-11', 'label': 'Vendredi 11 Avr — TP1 (08:00–10:00)', 'type': 'TP', 'salle': 'Lab1'},
      {'date': '2026-04-04', 'label': 'Vendredi 04 Avr — TP2 (08:00–10:00)', 'type': 'TP', 'salle': 'Lab1'},
    ],
    'Systèmes d\'exploitation': [
      {'date': '2026-04-09', 'label': 'Mercredi 09 Avr — TP1 (14:00–16:00)', 'type': 'TP', 'salle': 'Lab2'},
      {'date': '2026-04-02', 'label': 'Mercredi 02 Avr — TP2 (14:00–16:00)', 'type': 'TP', 'salle': 'Lab2'},
    ],
    'Mathématiques': [
      {'date': '2026-04-10', 'label': 'Jeudi 10 Avr — TD1 (10:30–12:30)', 'type': 'TD', 'salle': 'A101'},
      {'date': '2026-04-03', 'label': 'Jeudi 03 Avr — TD2 (10:30–12:30)', 'type': 'TD', 'salle': 'A101'},
    ],
  };

  String? _selectedMatiere;
  Map<String, dynamic>? _selectedSeance;
  bool _saving = false;

  final List<Map<String, dynamic>> _etudiants = [
    {'nom': 'Benali Sara',    'absent': false, 'justifie': false},
    {'nom': 'Cherif Karim',   'absent': false, 'justifie': false},
    {'nom': 'Djebbar Lina',   'absent': false, 'justifie': false},
    {'nom': 'Hamdi Youcef',   'absent': false, 'justifie': false},
    {'nom': 'Mansouri Rima',  'absent': false, 'justifie': false},
    {'nom': 'Ouali Mehdi',    'absent': false, 'justifie': false},
  ];

  int get _nbAbsents => _etudiants.where((e) => e['absent'] as bool).length;

  List<Map<String, dynamic>> get _seancesDispo {
    if (_selectedMatiere == null) return [];
    return List<Map<String, dynamic>>.from(
      _seancesTdTp[_selectedMatiere] ?? [],
    );
  }

  Future<void> _enregistrer() async {
    if (_selectedMatiere == null) {
      _showError('Veuillez sélectionner une matière.');
      return;
    }
    if (_selectedSeance == null) {
      _showError('Veuillez sélectionner la séance concernée.');
      return;
    }
    setState(() => _saving = true);
    await Future.delayed(const Duration(seconds: 1));
    setState(() => _saving = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          '$_nbAbsents absence(s) enregistrée(s) — ${_selectedSeance!['label']}',
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ));
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: AppColors.danger,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Saisir les absences'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEnseignant),
        ),
      ),
      body: Column(
        children: [
          // ── Info banner TD/TP uniquement ───────────────────────────────────
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.amber.withAlpha(15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.amber.withAlpha(60)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, color: AppColors.amber, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Les absences sont enregistrées uniquement pour les séances TD et TP.',
                    style: TextStyle(fontSize: 12, color: context.textPrimaryColor),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── Étape 1 : Sélectionner la matière ─────────────────────────────
          _StepHeader(step: '1', label: 'Matière concernée'),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _matieresTdTp.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final m = _matieresTdTp[i];
                final nom = m['nom'] as String;
                final colorIdx = m['colorIdx'] as int;
                final color = AppColors.moduleColors[colorIdx % AppColors.moduleColors.length];
                final selected = _selectedMatiere == nom;
                return GestureDetector(
                  onTap: () => setState(() {
                    _selectedMatiere = nom;
                    _selectedSeance = null;
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected ? color : context.surfaceColor,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: selected ? color : context.borderColor,
                        width: selected ? 0 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          m['code'] as String,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : color,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          nom.length > 12 ? '${nom.substring(0, 11)}…' : nom,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected ? Colors.white : context.textPrimaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          // ── Étape 2 : Sélectionner la séance ──────────────────────────────
          _StepHeader(step: '2', label: 'Séance (TD / TP)'),
          const SizedBox(height: 8),

          if (_selectedMatiere == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.borderColor),
                ),
                child: Text(
                  'Sélectionnez d\'abord une matière',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: context.textHintColor),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: _seancesDispo.map((seance) {
                  final selected = _selectedSeance == seance;
                  final isTP = seance['type'] == 'TP';
                  final typeColor = isTP ? AppColors.secondary : AppColors.teal;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedSeance = seance),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: selected ? typeColor.withAlpha(15) : context.surfaceColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? typeColor : context.borderColor,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: typeColor.withAlpha(20),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              seance['type'] as String,
                              style: TextStyle(color: typeColor, fontWeight: FontWeight.w700, fontSize: 11),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  seance['label'] as String,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                                Text(
                                  'Salle : ${seance['salle']}',
                                  style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            Icon(Icons.check_circle_rounded, color: typeColor, size: 20),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: 10),

          // ── Étape 3 : Liste étudiants ──────────────────────────────────────
          if (_selectedSeance != null) ...[
            _StepHeader(step: '3', label: 'Marquer les absences — $_nbAbsents absent${_nbAbsents > 1 ? 's' : ''}'),
            const SizedBox(height: 8),

            // Légende
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: Text('Étudiant', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                  Text('Absent', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor)),
                  const SizedBox(width: 28),
                  Text('Justifié', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor)),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            const SizedBox(height: 6),

            // Liste
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _etudiants.length,
                itemBuilder: (context, i) {
                  final e = _etudiants[i];
                  final absent = e['absent'] as bool;
                  final justifie = e['justifie'] as bool;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: absent ? AppColors.danger.withAlpha(10) : context.surfaceColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: absent ? AppColors.danger.withAlpha(80) : context.borderColor,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: absent ? AppColors.danger.withAlpha(20) : AppColors.success.withAlpha(20),
                          child: Text(
                            (e['nom'] as String).split(' ').map((w) => w[0]).take(2).join(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: absent ? AppColors.danger : AppColors.success,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            e['nom'] as String,
                            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: context.textPrimaryColor),
                          ),
                        ),
                        Switch(
                          value: absent,
                          activeThumbColor: AppColors.danger,
                          activeTrackColor: AppColors.danger.withAlpha(80),
                          onChanged: (v) => setState(() {
                            _etudiants[i]['absent'] = v;
                            if (!v) _etudiants[i]['justifie'] = false;
                          }),
                        ),
                        AnimatedOpacity(
                          opacity: absent ? 1.0 : 0.3,
                          duration: const Duration(milliseconds: 200),
                          child: Switch(
                            value: justifie,
                            activeThumbColor: AppColors.success,
                            activeTrackColor: AppColors.success.withAlpha(80),
                            onChanged: absent ? (v) => setState(() => _etudiants[i]['justifie'] = v) : null,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ] else
            const Spacer(),

          // ── Bouton enregistrer ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _selectedSeance != null
                      ? AppColors.primaryGradient
                      : LinearGradient(colors: [context.borderColor, context.borderColor]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ElevatedButton.icon(
                  onPressed: (_saving || _selectedSeance == null) ? null : _enregistrer,
                  icon: _saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_rounded, color: Colors.white),
                  label: const Text(
                    'Enregistrer les absences',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  final String step, label;
  const _StepHeader({required this.step, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
            child: Center(
              child: Text(step, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimaryColor)),
        ],
      ),
    );
  }
}
