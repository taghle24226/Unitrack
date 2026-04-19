import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class SimulateurScreen extends StatefulWidget {
  const SimulateurScreen({super.key});

  @override
  State<SimulateurScreen> createState() => _SimulateurScreenState();
}

class _SimulateurScreenState extends State<SimulateurScreen> {
  final _matieres = [
    {'nom': 'Mathématiques', 'coeff': 3, 'colorIdx': 0},
    {'nom': 'Algorithmique',  'coeff': 3, 'colorIdx': 1},
    {'nom': 'Bases de données','coeff': 2,'colorIdx': 2},
    {'nom': 'Réseaux',        'coeff': 2, 'colorIdx': 3},
    {'nom': 'SE',             'coeff': 3, 'colorIdx': 4},
    {'nom': 'Anglais',        'coeff': 1, 'colorIdx': 5},
  ];

  late List<double> _notes;

  @override
  void initState() {
    super.initState();
    _notes = List.filled(_matieres.length, 10.0);
  }

  double get _moyenne {
    double total = 0, coeff = 0;
    for (int i = 0; i < _matieres.length; i++) {
      total += _notes[i] * (_matieres[i]['coeff'] as int);
      coeff += _matieres[i]['coeff'] as int;
    }
    return coeff > 0 ? total / coeff : 0;
  }

  String get _mention {
    final m = _moyenne;
    if (m >= 16) return 'Très Bien';
    if (m >= 14) return 'Bien';
    if (m >= 12) return 'Assez Bien';
    if (m >= 10) return 'Passable';
    return 'Insuffisant';
  }

  Color get _color {
    final m = _moyenne;
    if (m >= 14) return AppColors.success;
    if (m >= 10) return AppColors.warning;
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final moy = _moyenne;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Simulateur de notes'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.prediction),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _notes = List.filled(_matieres.length, 10.0)),
            child: const Text('Réinitialiser', style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Résultat en temps réel
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [_color, _color.withAlpha(180)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Simulation en temps réel', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                        moy.toStringAsFixed(2),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 36, letterSpacing: -1),
                      ),
                      Text('/20 · $_mention', style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 14)),
                    ],
                  ),
                ),
                Column(
                  children: [
                    _ResultBadge(
                      label: moy >= 10 ? '✓ Validé' : '✗ Non validé',
                      color: moy >= 10 ? Colors.white : Colors.orange,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Sliders par matière
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _matieres.length,
              itemBuilder: (context, i) {
                final m = _matieres[i];
                final color = AppColors.moduleColors[m['colorIdx'] as int];
                final note = _notes[i];
                final noteColor = AppColors.noteColor(note);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10, height: 10,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(m['nom'] as String, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimaryColor))),
                          Text('Coeff. ${m['coeff']}', style: TextStyle(fontSize: 11, color: context.textSecondaryColor)),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: noteColor.withAlpha(20), borderRadius: BorderRadius.circular(8)),
                            child: Text('${note.toStringAsFixed(1)}/20', style: TextStyle(color: noteColor, fontWeight: FontWeight.w700, fontSize: 13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: color,
                          inactiveTrackColor: color.withAlpha(30),
                          thumbColor: color,
                          overlayColor: color.withAlpha(30),
                          trackHeight: 4,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                        ),
                        child: Slider(
                          value: note,
                          min: 0,
                          max: 20,
                          divisions: 40,
                          onChanged: (v) => setState(() => _notes[i] = v),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('0', style: TextStyle(fontSize: 10, color: context.textHintColor)),
                          Text('10 (seuil)', style: TextStyle(fontSize: 10, color: context.textHintColor)),
                          Text('20', style: TextStyle(fontSize: 10, color: context.textHintColor)),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _ResultBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}
