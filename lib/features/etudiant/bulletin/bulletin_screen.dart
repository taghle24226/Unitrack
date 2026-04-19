import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../services/pdf_service.dart';
import '../../auth/providers/auth_provider.dart';

class BulletinScreen extends ConsumerWidget {
  const BulletinScreen({super.key});

  static const _notes = [
    {'matiere': 'Mathématiques', 'code': 'MATH', 'td': 13.0, 'tp': 14.0, 'exam': 15.0, 'moy': 14.5, 'abs': 2, 'credits': 6, 'coeff': 3, 'colorIdx': 0},
    {'matiere': 'Algorithmique',  'code': 'ALGO', 'td': 17.0, 'tp': 15.0, 'exam': 16.0, 'moy': 16.0, 'abs': 0, 'credits': 5, 'coeff': 3, 'colorIdx': 1},
    {'matiere': 'Bases de données','code': 'BDD', 'td': 11.0, 'tp': 12.0, 'exam': 11.5, 'moy': 11.5, 'abs': 3, 'credits': 4, 'coeff': 2, 'colorIdx': 2},
    {'matiere': 'Réseaux',        'code': 'RES',  'td': 9.0,  'tp': 10.0, 'exam': 8.5,  'moy': 9.0,  'abs': 1, 'credits': 4, 'coeff': 2, 'colorIdx': 3},
    {'matiere': 'SE',             'code': 'SE',   'td': 12.0, 'tp': null,  'exam': 13.5, 'moy': 13.0, 'abs': 1, 'credits': 5, 'coeff': 3, 'colorIdx': 4},
    {'matiere': 'Anglais',        'code': 'ANG',  'td': 15.0, 'tp': null,  'exam': 15.0, 'moy': 15.0, 'abs': 0, 'credits': 2, 'coeff': 1, 'colorIdx': 5},
  ];

  double get _moyenne {
    double total = 0, coeffTotal = 0;
    for (final n in _notes) {
      total += (n['moy'] as double) * (n['coeff'] as int);
      coeffTotal += n['coeff'] as int;
    }
    return coeffTotal > 0 ? total / coeffTotal : 0;
  }

  String get _mention {
    final m = _moyenne;
    if (m >= 16) return 'Très Bien';
    if (m >= 14) return 'Bien';
    if (m >= 12) return 'Assez Bien';
    if (m >= 10) return 'Passable';
    return 'Insuffisant';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final moy = _moyenne;
    final moyColor = AppColors.noteColor(moy);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Bulletin de notes'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.dashboardEtudiant),
        ),
        actions: [
          userAsync.whenData((user) => user).value != null
              ? IconButton(
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  tooltip: 'Exporter PDF',
                  onPressed: () async {
                    final user = userAsync.value!;
                    final pdf = PdfService();
                    try {
                      final path = await pdf.genererBulletin(
                        user: user,
                        notes: _notes.map((n) => {
                          'matiere': n['matiere'],
                          'td': n['td'],
                          'tp': n['tp'],
                          'exam': n['exam'],
                          'moyenne': n['moy'],
                          'absences': n['abs'],
                        }).toList(),
                        moyenne: moy,
                        mention: _mention,
                        semestre: 'Semestre 1',
                        anneeUniv: '2025-2026',
                        datePublication: DateTime.now(),
                      );
                      await pdf.partager(path);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Erreur PDF: $e'), backgroundColor: AppColors.danger),
                        );
                      }
                    }
                  },
                )
              : const SizedBox.shrink(),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // En-tête bulletin
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: userAsync.when(
                loading: () => const CircularProgressIndicator(color: Colors.white),
                error: (_, __) => const Text('Erreur', style: TextStyle(color: Colors.white)),
                data: (user) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.school_rounded, color: Colors.white70, size: 16),
                        const SizedBox(width: 6),
                        const Text('UniTrack — Bulletin officiel', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white.withAlpha(30), borderRadius: BorderRadius.circular(8)),
                          child: const Text('2025-2026', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${user?.prenom ?? ''} ${user?.nom ?? ''}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 4),
                    Text('${user?.filiere ?? ''} · ${user?.niveau ?? ''} · Semestre 1',
                        style: TextStyle(color: Colors.white.withAlpha(200), fontSize: 13)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _BulletinStat(label: 'Moyenne', value: moy.toStringAsFixed(2), unit: '/20'),
                        const SizedBox(width: 12),
                        _BulletinStat(label: 'Mention', value: _mention, unit: ''),
                        const SizedBox(width: 12),
                        _BulletinStat(
                          label: 'Crédits',
                          value: '${_notes.fold<int>(0, (s, n) => s + (n['credits'] as int))}',
                          unit: 'ECTS',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Tableau des notes
            Container(
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderColor),
              ),
              child: Column(
                children: [
                  // En-tête tableau
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: context.surfaceVariantColor,
                      borderRadius: const BorderRadius.only(topLeft: Radius.circular(14), topRight: Radius.circular(14)),
                    ),
                    child: Row(
                      children: [
                        Expanded(flex: 3, child: Text('Matière', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                        Expanded(child: Text('TD', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                        Expanded(child: Text('TP', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                        Expanded(child: Text('Exam', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                        Expanded(child: Text('Moy.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                        Expanded(child: Text('Abs.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: context.textSecondaryColor))),
                      ],
                    ),
                  ),
                  // Lignes
                  ..._notes.asMap().entries.map((entry) {
                    final i = entry.key;
                    final n = entry.value;
                    final color = AppColors.moduleColors[n['colorIdx'] as int];
                    final moy = n['moy'] as double;
                    final noteColor = AppColors.noteColor(moy);
                    return Container(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: context.borderColor, width: 0.5)),
                        color: i.isOdd ? context.surfaceVariantColor.withAlpha(60) : null,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                Container(
                                  width: 8, height: 8,
                                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(n['matiere'] as String, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          Expanded(child: Text(_fmt(n['td']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
                          Expanded(child: Text(_fmt(n['tp']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
                          Expanded(child: Text(_fmt(n['exam']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
                          Expanded(
                            child: Text(
                              moy.toStringAsFixed(1),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: noteColor),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${n['abs']}',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: (n['abs'] as int) > 2 ? AppColors.danger : context.textSecondaryColor),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  // Ligne total
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: moyColor.withAlpha(15),
                      border: Border(top: BorderSide(color: moyColor.withAlpha(60), width: 1)),
                      borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(14), bottomRight: Radius.circular(14)),
                    ),
                    child: Row(
                      children: [
                        const Expanded(flex: 3, child: Text('MOYENNE GÉNÉRALE', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                        const Expanded(child: SizedBox()),
                        const Expanded(child: SizedBox()),
                        const Expanded(child: SizedBox()),
                        Expanded(
                          child: Text(
                            moy.toStringAsFixed(2),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: moyColor),
                          ),
                        ),
                        const Expanded(child: SizedBox()),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Bouton exporter
            SizedBox(
              width: double.infinity,
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final user = userAsync.value;
                    if (user == null) return;
                    final pdf = PdfService();
                    try {
                      final path = await pdf.genererBulletin(
                        user: user,
                        notes: _notes.map((n) => {'matiere': n['matiere'], 'td': n['td'], 'tp': n['tp'], 'exam': n['exam'], 'moyenne': n['moy'], 'absences': n['abs']}).toList(),
                        moyenne: moy,
                        mention: _mention,
                        semestre: 'Semestre 1',
                        anneeUniv: '2025-2026',
                        datePublication: DateTime.now(),
                      );
                      await pdf.partager(path);
                    } catch (e) {
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur PDF: $e'), backgroundColor: AppColors.danger));
                    }
                  },
                  icon: const Icon(Icons.download_rounded, color: Colors.white),
                  label: const Text('Télécharger le bulletin PDF', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(dynamic val) => val == null ? '—' : (val as double).toStringAsFixed(1);
}

class _BulletinStat extends StatelessWidget {
  final String label, value, unit;
  const _BulletinStat({required this.label, required this.value, required this.unit});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(color: Colors.white.withAlpha(25), borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text('$value${unit.isNotEmpty ? ' $unit' : ''}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14), overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
