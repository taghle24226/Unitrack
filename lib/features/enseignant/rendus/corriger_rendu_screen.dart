import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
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
      backgroundColor: context.bgColor,
      appBar: barreApp('Corriger le rendu', accueil: AppRoutes.rendus),
      body: VueAsync(
        valeur: rendus,
        reessayer: () => ref.invalidate(rendusEnseignantProvider),
        contenu: (_) => const EtatVide(
            icone: Icons.search_off_rounded, titre: 'Rendu introuvable'),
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
      afficherMessage(context, 'Entrez une note entre 0 et 20.', erreur: true);
      return;
    }
    final ok = await soumettre(
      () => ref
          .read(repositoryProvider)
          .corrigerRendu(widget.rendu.id, note, _feedbackCtrl.text.trim()),
      succes: 'Correction enregistrée',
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
        backgroundColor: context.bgColor,
        appBar: barreApp('Corriger le rendu', accueil: AppRoutes.rendus),
        body: ListView(
          padding: margesPage(context),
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
                        if (rendu.rendusAt != null)
                          Text('Rendu le ${dateHeure(rendu.rendusAt!)}',
                              style: TextStyle(
                                  fontSize: 11, color: context.textHintColor)),
                      ],
                    ),
                  ),
                  rendu.statut == StatutRendu.corrige
                      ? const Etiquette('Corrigé', couleur: AppColors.success)
                      : const Etiquette('À corriger', couleur: AppColors.amber),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const TitreSection('Travail rendu'),
            const SizedBox(height: 10),
            if (rendu.texte != null)
              Carte(
                child: SelectableText(rendu.texte!,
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
            const TitreSection('Correction',
                gradient: AppColors.successGradient),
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
                      labelText: 'Note sur 20',
                      hintText: 'Ex : 15,5',
                      prefixIcon: const Icon(Icons.grade_rounded),
                      errorText:
                          _noteCtrl.text.trim().isNotEmpty && note == null
                              ? 'Entre 0 et 20'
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
              decoration: const InputDecoration(
                labelText: 'Commentaire pour l\'étudiant',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 28),
            GradientButton(
              label: 'Valider la correction',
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
