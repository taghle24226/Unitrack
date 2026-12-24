import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/depot_widgets.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/rendu_model.dart';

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

  Future<void> _valider() async {
    final note = Valider.note(_noteCtrl.text);
    if (note == null) {
      afficherMessage(context, t('Entrez une note entre 0 et 20.'),
          erreur: true);
      return;
    }
    final ok = await soumettre(
      () => ref
          .read(repositoryProvider)
          .corrigerRendu(widget.rendu.id, note, _feedbackCtrl.text.trim()),
      succes: t('Correction enregistrée'),
    );
    if (!ok || !mounted) return;
    setState(() => _modifie = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.retour(AppRoutes.rendus);
    });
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
                  rendu.statut == StatutRendu.corrige
                      ? Etiquette(t('Corrigé'), couleur: AppColors.success)
                      : Etiquette(t('À corriger'), couleur: AppColors.amber),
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
            const SizedBox(height: 20),
            TitreSection(t('Correction')),
            const SizedBox(height: 12),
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
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }
}
