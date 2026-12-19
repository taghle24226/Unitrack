import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/config_calcul_model.dart';

class ConfigCalculScreen extends ConsumerWidget {
  const ConfigCalculScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(configCalculProvider);
    // Le formulaire part de la configuration chargée, jamais d'une valeur par
    // défaut qu'un enregistrement trop rapide écraserait.
    if (config.hasValue) return _Formulaire(config.requireValue);
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: barreApp('Config. des calculs',
          accueil: AppRoutes.dashboardScolarite),
      body: VueAsync(
        valeur: config,
        reessayer: () => ref.invalidate(configCalculProvider),
        contenu: (_) => const SizedBox.shrink(),
      ),
    );
  }
}

class _Formulaire extends ConsumerStatefulWidget {
  final ConfigCalculModel initiale;
  const _Formulaire(this.initiale);

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> with SoumissionMixin {
  // Pourcentages entiers : pas d'erreur d'arrondi dans la somme.
  late int _td = _pct(widget.initiale.poidsTD);
  late int _tp = _pct(widget.initiale.poidsTP);
  late int _exam = _pct(widget.initiale.poidsExam);
  late int _tdSansTp = _pct(widget.initiale.poidsTDsansTP);
  late double _matiere = widget.initiale.seuilMatiere;
  late double _module = widget.initiale.seuilModule;
  late double _semestre = widget.initiale.seuilSemestre;
  bool _modifie = false;

  static int _pct(double v) => (v * 100).round().clamp(0, 100);

  int get _total => _td + _tp + _exam;

  Future<void> _sauvegarder() async {
    final ok = await soumettre(
      () => ref.read(repositoryProvider).enregistrerConfig({
        'poidsTD': _td / 100,
        'poidsTP': _tp / 100,
        'poidsExam': _exam / 100,
        'poidsTDsansTP': _tdSansTp / 100,
        'poidsExamSansTP': (100 - _tdSansTp) / 100,
        'seuilMatiere': _matiere,
        'seuilModule': _module,
        'seuilSemestre': _semestre,
      }),
      succes: 'Configuration enregistrée',
    );
    if (ok && mounted) setState(() => _modifie = false);
  }

  void _changer(void Function() f) => setState(() {
        f();
        _modifie = true;
      });

  @override
  Widget build(BuildContext context) {
    final mentions = widget.initiale.mentions;
    return GardeSaisie(
      modifie: _modifie,
      child: Scaffold(
        backgroundColor: context.bgColor,
        appBar: barreApp('Config. des calculs',
            accueil: AppRoutes.dashboardScolarite),
        body: ListView(
          padding: margesPage(context),
          children: [
            const TitreSection('Matières avec TP'),
            const SizedBox(height: 10),
            Carte(
              child: Column(
                children: [
                  _poids('TD', _td, AppColors.primary, (v) => _td = v),
                  _poids('TP', _tp, AppColors.success, (v) => _tp = v),
                  _poids('Examen', _exam, AppColors.accent, (v) => _exam = v),
                  _repartition([
                    (_td, AppColors.primary),
                    (_tp, AppColors.success),
                    (_exam, AppColors.accent),
                  ]),
                  const SizedBox(height: 10),
                  Text(
                      _total == 100
                          ? 'Total : 100 %'
                          : 'Total : $_total % — il doit faire 100 %',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.encre(_total == 100
                              ? AppColors.success
                              : AppColors.danger))),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const TitreSection('Matières sans TP'),
            const SizedBox(height: 10),
            Carte(
              child: Column(
                children: [
                  _poids(
                      'TD', _tdSansTp, AppColors.primary, (v) => _tdSansTp = v),
                  _repartition([
                    (_tdSansTp, AppColors.primary),
                    (100 - _tdSansTp, AppColors.accent),
                  ]),
                  const SizedBox(height: 10),
                  Text('Examen : ${100 - _tdSansTp} %',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const TitreSection('Seuils de validation',
                gradient: AppColors.successGradient),
            const SizedBox(height: 10),
            Carte(
              child: Column(
                children: [
                  _seuil('Matière', _matiere, (v) => _matiere = v),
                  _seuil('Module', _module, (v) => _module = v),
                  _seuil('Semestre', _semestre, (v) => _semestre = v),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const TitreSection('Mentions', gradient: AppColors.amberGradient),
            const SizedBox(height: 10),
            Carte(
              child: Column(
                children: [
                  for (final (label, cle) in const [
                    ('Très Bien', 'tb'),
                    ('Bien', 'bien'),
                    ('Assez Bien', 'ab'),
                    ('Passable', 'passable'),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                              child: Text(label,
                                  style: TextStyle(
                                      color: context.textPrimaryColor))),
                          Text('à partir de ${mentions[cle] ?? '—'}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: context.textSecondaryColor)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const BandeauInfo(
                'Les résultats déjà publiés ne sont pas recalculés.'),
            const SizedBox(height: 24),
            GradientButton(
              label: 'Enregistrer la configuration',
              icone: Icons.save_rounded,
              chargement: envoi,
              onPressed: _modifie && _total == 100 ? _sauvegarder : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _repartition(List<(int, Color)> parts) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (final (p, couleur) in parts)
                  if (p > 0)
                    Expanded(
                        flex: p,
                        child: ColoredBox(
                            color: couleur, child: const SizedBox.expand())),
              ],
            ),
          ),
        ),
      );

  Widget _poids(
          String label, int valeur, Color couleur, void Function(int) set) =>
      _curseur(
        label: label,
        texte: '$valeur %',
        valeur: valeur.toDouble(),
        max: 100,
        pas: 20,
        couleur: couleur,
        onChange: (v) => set(v.round()),
      );

  Widget _seuil(String label, double valeur, void Function(double) set) =>
      _curseur(
        label: label,
        texte: '${valeur.toStringAsFixed(1)}/20',
        valeur: valeur.clamp(0, 20),
        max: 20,
        pas: 40,
        couleur: AppColors.success,
        onChange: set,
      );

  Widget _curseur({
    required String label,
    required String texte,
    required double valeur,
    required double max,
    required int pas,
    required Color couleur,
    required void Function(double) onChange,
  }) =>
      Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: context.textPrimaryColor)),
              ),
              Text(texte,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: context.encre(couleur))),
            ],
          ),
          Slider(
            value: valeur,
            max: max,
            divisions: pas,
            activeColor: couleur,
            inactiveColor: couleur.withAlpha(45),
            semanticFormatterCallback: (_) => '$label, $texte',
            onChanged: envoi ? null : (v) => _changer(() => onChange(v)),
          ),
        ],
      );
}
