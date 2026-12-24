import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/matiere_model.dart';
import '../../../models/module_model.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

class CreditsScreen extends ConsumerStatefulWidget {
  final List<Promo> promos;
  const CreditsScreen({super.key, required this.promos});

  @override
  ConsumerState<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends ConsumerState<CreditsScreen> {
  late Promo _promo = widget.promos.first;

  void _formulaire(Widget contenu) =>
      ouvrirPanneau<void>(context, (_) => contenu);

  @override
  Widget build(BuildContext context) {
    final modules = ref.watch(modulesPromoProvider(_promo));
    final matieres = ref.watch(matieresPromoProvider(_promo));
    return Scaffold(
      appBar: barreApp(t('Modules et crédits'),
          accueil: AppRoutes.dashboardScolarite),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _formulaire(FormulaireModule(promo: _promo)),
        backgroundColor: AppColors.successFonce,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(t('Module')),
      ),
      body: Column(
        children: [
          Padding(
            padding: margesPage(context).copyWith(bottom: 8),
            child: SelecteurPromo(
                promos: widget.promos,
                promo: _promo,
                onChange: (p) => setState(() => _promo = p)),
          ),
          Expanded(
            child: VueAsync(
              valeur: combiner([modules, matieres],
                  () => (modules.requireValue, matieres.requireValue)),
              reessayer: () {
                ref.invalidate(modulesPromoProvider(_promo));
                ref.invalidate(matieresPromoProvider(_promo));
              },
              contenu: (d) => d.$1.isEmpty
                  ? EtatVide(
                      icone: Icons.folder_open_rounded,
                      titre: t('Aucun module'),
                      message: t(
                          'Créez un module, puis ajoutez-y les matières de cette promotion.'),
                    )
                  : _liste(d.$1, d.$2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _liste(List<ModuleModel> modules, List<MatiereModel> matieres) {
    final marges = margesPage(context);
    return ListView(
      padding: marges.copyWith(bottom: marges.bottom + 72),
      children: [
        BandeauPage(
          gradient: degrade(AppColors.successFonce),
          child: Row(
            children: [
              Expanded(
                child: Text(t('Total des crédits'),
                    style: const TextStyle(color: Colors.white, fontSize: 15)),
              ),
              Text('${matieres.fold<int>(0, (s, m) => s + m.credits)} ECTS',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 22)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final module in modules)
          _CarteModule(
            module: module,
            matieres: [
              for (final m in matieres)
                if (m.moduleId == module.id) m,
            ],
            onModifier: () =>
                _formulaire(FormulaireModule(promo: _promo, module: module)),
            onMatiere: (m) => _formulaire(
                FormulaireMatiere(promo: _promo, module: module, matiere: m)),
          ),
      ],
    );
  }
}

class _CarteModule extends StatelessWidget {
  final ModuleModel module;
  final List<MatiereModel> matieres;
  final VoidCallback onModifier;
  final ValueChanged<MatiereModel?> onMatiere;

  const _CarteModule({
    required this.module,
    required this.matieres,
    required this.onModifier,
    required this.onMatiere,
  });

  @override
  Widget build(BuildContext context) {
    final total = matieres.fold<int>(0, (s, m) => s + m.credits);
    final ecart = total != module.creditsTotal;
    return Carte(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 6),
      bordure: module.couleur.withAlpha(90),
      child: Column(
        children: [
          ListTile(
            leading: Container(
              width: 8,
              height: 36,
              decoration: BoxDecoration(
                  color: module.couleur,
                  borderRadius: BorderRadius.circular(4)),
            ),
            title: Text(module.nom,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
                t('{semestre} · {total}/{creditsTotal} crédits', {
                  'semestre': Semestre.label(module.semestre),
                  'total': total,
                  'creditsTotal': module.creditsTotal
                }),
                style: TextStyle(
                    fontSize: 12,
                    color: ecart
                        ? context.encre(AppColors.amber)
                        : context.textSecondaryColor)),
            trailing: IconButton(
              tooltip: t('Modifier le module {nom}', {'nom': module.nom}),
              icon: const Icon(Icons.edit_rounded, size: 20),
              onPressed: onModifier,
            ),
          ),
          for (final m in matieres)
            ListTile(
              dense: true,
              onTap: () => onMatiere(m),
              title: Text(m.nom, style: const TextStyle(fontSize: 14)),
              subtitle: Text(
                  '${m.enseignantNom.isEmpty ? t('Sans enseignant') : m.enseignantNom} · ${t('coeff. {n}', {
                        'n': m.coefficient
                      })}',
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
              trailing: Etiquette(t('{n} cr.', {'n': m.credits}),
                  couleur: AppColors.success),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextButton.icon(
                onPressed: () => onMatiere(null),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(t('Ajouter une matière')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cadre commun aux deux formulaires, au-dessus du clavier.
class _Feuille extends StatelessWidget {
  final GlobalKey<FormState> cle;
  final String titre;
  final List<Widget> champs;
  final bool envoi;
  final VoidCallback onValider;

  const _Feuille({
    required this.cle,
    required this.titre,
    required this.champs,
    required this.envoi,
    required this.onValider,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 +
                MediaQuery.viewInsetsOf(context).bottom +
                MediaQuery.paddingOf(context).bottom),
        child: Form(
          key: cle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(titre,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor)),
              for (final c in champs) ...[const SizedBox(height: 14), c],
              const SizedBox(height: 22),
              GradientButton(
                label: t('Enregistrer'),
                icone: Icons.save_rounded,
                gradient: AppColors.successGradient,
                chargement: envoi,
                onPressed: onValider,
              ),
            ],
          ),
        ),
      );
}

class FormulaireModule extends ConsumerStatefulWidget {
  final Promo promo;
  final ModuleModel? module;
  const FormulaireModule({super.key, required this.promo, this.module});

  @override
  ConsumerState<FormulaireModule> createState() => _FormulaireModuleState();
}

class _FormulaireModuleState extends ConsumerState<FormulaireModule>
    with SoumissionMixin {
  static const _couleurs = [
    '#4F6EF7', '#10B981', '#F97316', '#7C5CBF', '#EC4899', '#0EA5A4', //
  ];

  final _cle = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: widget.module?.nom);
  late final _credits =
      TextEditingController(text: widget.module?.creditsTotal.toString());
  late String _semestre = widget.module?.semestre ?? 'S1';
  late String _couleur = widget.module?.couleurHex ?? _couleurs.first;

  Future<void> _valider() async {
    if (!_cle.currentState!.validate()) return;
    final ok = await soumettre(
      () => ref.read(repositoryProvider).enregistrerModule(ModuleModel(
            id: widget.module?.id ?? '',
            nom: _nom.text.trim(),
            couleurHex: _couleur,
            filiere: widget.promo.filiere,
            niveau: widget.promo.niveau,
            semestre: _semestre,
            creditsTotal: int.parse(_credits.text.trim()),
            seuilOverride: widget.module?.seuilOverride,
          )),
      succes: t('Module enregistré'),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => _Feuille(
        cle: _cle,
        titre: widget.module == null
            ? t('Nouveau module · {label}', {'label': widget.promo.label})
            : t('Modifier le module'),
        envoi: envoi,
        onValider: _valider,
        champs: [
          TextFormField(
            controller: _nom,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: t('Nom du module')),
            validator: Valider.requis,
          ),
          TextFormField(
            controller: _credits,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: t('Crédits du module')),
            validator: Valider.entier(1, 60),
          ),
          // Les matières portent le semestre de leur module : le changer ici les
          // laisserait sur l'ancien.
          if (widget.module == null)
            ChoixPastilles<String>(
              options: [
                for (final s in ref.watch(codesSemestresProvider))
                  (s, t(Semestre.label(s))),
              ],
              valeur: _semestre,
              onChange: (s) => setState(() => _semestre = s),
            ),
          Wrap(
            spacing: 4,
            children: [
              for (final (i, c) in _couleurs.indexed)
                IconButton(
                  tooltip: t('Couleur {i}', {'i': i + 1}),
                  isSelected: c == _couleur,
                  onPressed: () => setState(() => _couleur = c),
                  icon: Icon(
                    c == _couleur
                        ? Icons.check_circle_rounded
                        : Icons.circle_rounded,
                    size: 30,
                    color: Color(int.parse('FF${c.substring(1)}', radix: 16)),
                  ),
                ),
            ],
          ),
        ],
      );

  @override
  void dispose() {
    _nom.dispose();
    _credits.dispose();
    super.dispose();
  }
}

class FormulaireMatiere extends ConsumerStatefulWidget {
  final Promo promo;
  final ModuleModel module;
  final MatiereModel? matiere;
  const FormulaireMatiere(
      {super.key, required this.promo, required this.module, this.matiere});

  @override
  ConsumerState<FormulaireMatiere> createState() => _FormulaireMatiereState();
}

class _FormulaireMatiereState extends ConsumerState<FormulaireMatiere>
    with SoumissionMixin {
  final _cle = GlobalKey<FormState>();
  late final _nom = TextEditingController(text: widget.matiere?.nom);
  late final _credits =
      TextEditingController(text: widget.matiere?.credits.toString());
  late final _coefficient =
      TextEditingController(text: '${widget.matiere?.coefficient ?? 1}');
  late String _enseignant = widget.matiere?.enseignantId ?? '';
  late bool _aTP = widget.matiere?.aTP ?? false;

  Future<void> _valider(List<UserModel> enseignants) async {
    if (!_cle.currentState!.validate()) return;
    final choisi = enseignants.where((u) => u.uid == _enseignant).firstOrNull;
    final ok = await soumettre(
      () => ref.read(repositoryProvider).enregistrerMatiere(MatiereModel(
            id: widget.matiere?.id ?? '',
            moduleId: widget.module.id,
            enseignantId: _enseignant,
            enseignantNom: choisi?.nomComplet ??
                (_enseignant.isEmpty
                    ? ''
                    : widget.matiere?.enseignantNom ?? ''),
            nom: _nom.text.trim(),
            promoId: widget.promo.id,
            semestre: widget.module.semestre,
            credits: int.parse(_credits.text.trim()),
            coefficient: int.parse(_coefficient.text.trim()),
            aTP: _aTP,
            statut: widget.matiere?.statut ?? StatutMatiere.active,
          )),
      succes: t('Matière enregistrée'),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final enseignants = [
      for (final u in ref.watch(personnelProvider).valueOrNull ?? <UserModel>[])
        if (u.estEnseignant && u.compteValide) u,
    ];
    return _Feuille(
      cle: _cle,
      titre: widget.matiere == null
          ? t('Nouvelle matière · {nom}', {'nom': widget.module.nom})
          : t('Modifier la matière'),
      envoi: envoi,
      onValider: () => _valider(enseignants),
      champs: [
        TextFormField(
          controller: _nom,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: t('Nom de la matière')),
          validator: Valider.requis,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _credits,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: t('Crédits')),
                validator: Valider.entier(1, 30),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _coefficient,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: t('Coefficient')),
                validator: Valider.entier(1, 20),
              ),
            ),
          ],
        ),
        DropdownButtonFormField<String>(
          key: ValueKey(enseignants.length),
          initialValue:
              enseignants.any((u) => u.uid == _enseignant) ? _enseignant : '',
          isExpanded: true,
          decoration: InputDecoration(labelText: t('Enseignant')),
          items: [
            DropdownMenuItem(value: '', child: Text(t('À définir'))),
            for (final u in enseignants)
              DropdownMenuItem(
                  value: u.uid,
                  child: Text(u.nomComplet, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _enseignant = v!),
        ),
        SwitchListTile(
          value: _aTP,
          onChanged: (v) => setState(() => _aTP = v),
          contentPadding: EdgeInsets.zero,
          title: Text(t('Cette matière comporte des TP')),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nom.dispose();
    _credits.dispose();
    _coefficient.dispose();
    super.dispose();
  }
}
