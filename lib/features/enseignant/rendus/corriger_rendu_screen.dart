import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/depot_widgets.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/devoir_model.dart';
import '../../../models/fiche.dart';
import '../../../models/rendu_model.dart';
import '../../classes/historique_rendu.dart';

class CorrigerRenduScreen extends ConsumerWidget {
  final String renduId;
  const CorrigerRenduScreen({super.key, required this.renduId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rendus = ref.watch(rendusEnseignantProvider);
    final rendu = rendus.valueOrNull?.where((r) => r.id == renduId).firstOrNull;
    // L'état du formulaire est créé une fois le rendu chargé, pour partir de la
    // note déjà enregistrée.
    if (rendu != null) return _Formulaire(rendu);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Corriger le rendu'),
          accueil: AppRoutes.rendus, verre: true),
      body: VueAsync(
        valeur: rendus,
        reessayer: () => ref.invalidate(rendusEnseignantProvider),
        contenu: (_) => EtatVide(
            icone: Icons.search_off_rounded, titre: t('Rendu introuvable')),
      ),
    );
  }
}

class _Formulaire extends ConsumerStatefulWidget {
  final RenduModel rendu;
  const _Formulaire(this.rendu);

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> with SoumissionMixin {
  late final _noteCtrl =
      TextEditingController(text: widget.rendu.note?.toString() ?? '');
  late final _feedbackCtrl =
      TextEditingController(text: widget.rendu.feedback ?? '');
  bool _modifie = false;
  late final List<TextEditingController> _points;
  late final List<Critere> _criteres = ref
          .read(devoirsEnseignantProvider)
          .valueOrNull
          ?.where((d) => d.id == widget.rendu.devoirId)
          .firstOrNull
          ?.criteres ??
      const [];

  @override
  void initState() {
    super.initState();
    final obtenus = widget.rendu.criteres;
    _points = [
      for (var i = 0; i < _criteres.length; i++)
        TextEditingController(
            text: i < obtenus.length ? nombre(obtenus[i]) : ''),
    ];
    if (widget.rendu.statut != StatutRendu.corrige) _reprendreBrouillon();
  }

  /// Un brouillon enregistré sur un autre appareil est repris, sauf si une
  /// saisie a déjà commencé ici.
  Future<void> _reprendreBrouillon() async {
    final Fiche? b;
    try {
      b = await ref.read(repositoryProvider).brouillon(widget.rendu.id);
    } catch (_) {
      return;
    }
    if (b == null || !mounted || _modifie) return;
    final textes = b.textes('criteres');
    setState(() {
      _noteCtrl.text = b!.texte('note');
      _feedbackCtrl.text = b.texte('feedback');
      for (var i = 0; i < _points.length && i < textes.length; i++) {
        _points[i].text = textes[i];
      }
    });
  }

  double? _point(int i) {
    final v = double.tryParse(_points[i].text.trim().replaceAll(',', '.'));
    return v != null && v >= 0 && v <= _criteres[i].sur ? v : null;
  }

  /// La grille est ramenée sur 20 quel que soit son total.
  void _calculer() {
    final points = [for (var i = 0; i < _points.length; i++) _point(i)];
    setState(() {
      _modifie = true;
      if (points.contains(null)) return;
      final total = _criteres.fold<double>(0, (s, c) => s + c.sur);
      final note = points.fold<double>(0, (s, p) => s + p!) / total * 20;
      _noteCtrl.text = nombre((note * 100).round() / 100);
    });
  }

  Future<void> _brouillon() async {
    final ok = await soumettre(
      () => ref.read(repositoryProvider).garderBrouillon(widget.rendu.id, {
        'note': _noteCtrl.text.trim(),
        'feedback': _feedbackCtrl.text.trim(),
        'criteres': [for (final p in _points) p.text.trim()],
      }),
      succes: t('Brouillon enregistré. L\'étudiant ne le voit pas.'),
    );
    if (ok && mounted) setState(() => _modifie = false);
  }

  Future<void> _retourner() async {
    if (_feedbackCtrl.text.trim().isEmpty) {
      afficherMessage(
          context, t('Expliquez dans le commentaire ce qui est attendu.'),
          erreur: true);
      return;
    }
    if (!await confirmer(context,
        titre: t('Demander une nouvelle version ?'),
        message: t(
            'Le travail revient à l\'étudiant sans note. Cette version reste dans l\'historique.'),
        action: t('Retourner'))) {
      return;
    }
    final ok = await soumettre(
      () => ref
          .read(repositoryProvider)
          .retournerRendu(widget.rendu, _feedbackCtrl.text.trim()),
      succes: t('Travail retourné'),
    );
    if (ok && mounted) _quitter();
  }

  void _quitter() {
    setState(() => _modifie = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.retour(AppRoutes.rendus);
    });
  }

  Future<void> _valider() async {
    final note = Valider.note(_noteCtrl.text);
    if (note == null) {
      afficherMessage(context, t('Entrez une note entre 0 et 20.'),
          erreur: true);
      return;
    }
    final ok = await soumettre(
      () => ref.read(repositoryProvider).corrigerRendu(
          widget.rendu.id, note, _feedbackCtrl.text.trim(),
          criteres: [
            for (var i = 0; i < _points.length; i++) _point(i) ?? 0,
          ]),
      succes: t('Correction enregistrée'),
    );
    if (ok && mounted) _quitter();
  }

  @override
  Widget build(BuildContext context) {
    final rendu = widget.rendu;
    final note = Valider.note(_noteCtrl.text);
    return GardeSaisie(
      modifie: _modifie,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: barreApp(t('Corriger le rendu'),
            accueil: AppRoutes.rendus, verre: true),
        body: ListView(
          padding: margesPage(context, sousBarre: true),
          children: [
            Carte(
              child: Row(
                children: [
                  Avatar(rendu.etudiantNom, rayon: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rendu.etudiantNom,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: context.textPrimaryColor)),
                        Text(rendu.devoirTitre,
                            style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondaryColor)),
                      ],
                    ),
                  ),
                  switch (rendu.statut) {
                    StatutRendu.corrige =>
                      Etiquette(t('Corrigé'), couleur: AppColors.success),
                    StatutRendu.aReprendre =>
                      Etiquette(t('Retourné'), couleur: AppColors.indigo),
                    _ => Etiquette(t('À corriger'), couleur: AppColors.amber),
                  },
                ],
              ),
            ),
            const SizedBox(height: 20),
            TitreSection(t('Travail rendu')),
            const SizedBox(height: 10),
            SuiviDepot(rendu, ref.watch(echeancesProvider)[rendu.devoirId]),
            const SizedBox(height: 10),
            if (rendu.texte != null)
              Carte(
                child: SelectableText(rendu.texte!,
                    textDirection: TexteLibre.sens(rendu.texte!),
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: context.textPrimaryColor)),
              ),
            if (rendu.fichier != null) ...[
              const SizedBox(height: 10),
              LienFichier(rendu.fichier!),
            ],
            HistoriqueRendu(rendu.id),
            const SizedBox(height: 20),
            TitreSection(t('Correction')),
            const SizedBox(height: 12),
            for (final (i, c) in _criteres.indexed) ...[
              TextField(
                controller: _points[i],
                enabled: !envoi,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => _calculer(),
                decoration: InputDecoration(
                  labelText: c.nom,
                  suffixText: t('sur {n}', {'n': nombre(c.sur)}),
                  errorText:
                      _points[i].text.trim().isNotEmpty && _point(i) == null
                          ? t('Entre 0 et {n}', {'n': nombre(c.sur)})
                          : null,
                ),
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _noteCtrl,
                    enabled: !envoi,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() => _modifie = true),
                    decoration: InputDecoration(
                      labelText: t('Note sur 20'),
                      hintText: t('Ex : 15,5'),
                      prefixIcon: const Icon(Icons.grade_rounded),
                      errorText:
                          _noteCtrl.text.trim().isNotEmpty && note == null
                              ? t('Entre 0 et 20')
                              : null,
                    ),
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(width: 12),
                  PastilleNote(note),
                ],
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _feedbackCtrl,
              enabled: !envoi,
              onChanged: (_) => setState(() => _modifie = true),
              minLines: 4,
              maxLines: 10,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: t('Commentaire pour l\'étudiant'),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 28),
            GradientButton(
              label: t('Valider la correction'),
              icone: Icons.check_circle_rounded,
              gradient: AppColors.successGradient,
              chargement: envoi,
              onPressed: _valider,
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (rendu.statut != StatutRendu.corrige)
                  OutlinedButton(
                      onPressed: envoi ? null : _brouillon,
                      child: Text(t('Garder en brouillon'))),
                OutlinedButton(
                    onPressed: envoi ? null : _retourner,
                    child: Text(t('Demander une nouvelle version'))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _feedbackCtrl.dispose();
    for (final p in _points) {
      p.dispose();
    }
    super.dispose();
  }
}
