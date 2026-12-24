import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/cours_model.dart';
import '../../../models/fiche.dart';
import '../../auth/providers/session_provider.dart';

/// Affiché tant qu'aucune matière n'est attribuée à l'enseignant.
class AucuneMatiere extends StatelessWidget {
  const AucuneMatiere({super.key});

  @override
  Widget build(BuildContext context) => EtatVide(
        icone: Icons.book_rounded,
        titre: t('Aucune matière attribuée'),
        message: t('La scolarité doit d\'abord vous attribuer une matière.'),
      );
}

class CreerCoursScreen extends ConsumerStatefulWidget {
  /// Classe destinataire, vide pour toute la promotion.
  final String classeId;
  const CreerCoursScreen({super.key, this.classeId = ''});

  @override
  ConsumerState<CreerCoursScreen> createState() => _CreerCoursScreenState();
}

class _CreerCoursScreenState extends ConsumerState<CreerCoursScreen>
    with SoumissionMixin {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _contenuCtrl = TextEditingController();
  final _chapitreCtrl = TextEditingController();
  final _liensCtrl = TextEditingController();
  String? _matiere;
  FichierChoisi? _fichier;
  bool _enregistre = false;

  bool get _modifie =>
      !_enregistre &&
      (_titreCtrl.text.isNotEmpty ||
          _contenuCtrl.text.isNotEmpty ||
          _fichier != null);

  /// Adresses web saisies, une par ligne.
  List<String> get _liens => [
        for (final l in _liensCtrl.text.split('\n'))
          if (l.trim().isNotEmpty) l.trim(),
      ];

  Future<void> _sauvegarder(StatutCours statut, Fiche? classe) async {
    if (!_formKey.currentState!.validate()) return;
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    if (uid == null) return;
    final repo = ref.read(repositoryProvider);
    final fichiers = <String>[];
    final ok = await soumettre(
      avant: () async {
        if (_fichier == null) return;
        fichiers.add(await repo.envoyerFichier(
            dossier: 'cours',
            uid: uid,
            octets: _fichier!.octets,
            nom: _fichier!.nom));
      },
      () => repo.creerCours(CoursModel(
        id: '',
        matiereId: classe?.texte('matiereId') ?? _matiere!,
        enseignantId: uid,
        classeId: widget.classeId,
        cible: classe != null
            ? 'classe_${widget.classeId}'
            : ref
                .read(matieresEnseignantProvider)
                .requireValue
                .firstWhere((m) => m.id == _matiere)
                .promoId,
        chapitre: _chapitreCtrl.text.trim(),
        liens: _liens,
        titre: _titreCtrl.text.trim(),
        contenu: _contenuCtrl.text.trim(),
        fichiers: fichiers,
        statut: statut,
        createdAt: DateTime.now(),
      )),
      succes: statut == StatutCours.publie
          ? t('Cours publié')
          : t('Brouillon enregistré'),
    );
    if (!ok || !mounted) return;
    setState(() => _enregistre = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.retour(_accueil);
    });
  }

  String get _accueil => widget.classeId.isEmpty
      ? AppRoutes.coursEnseignant
      : '${AppRoutes.classesEnseignant}/${widget.classeId}';

  @override
  Widget build(BuildContext context) {
    final pourClasse = widget.classeId.isNotEmpty;
    final classe = pourClasse
        ? ref.watch(classeProvider(widget.classeId))
        : const AsyncData<Fiche?>(null);
    final matieres = ref.watch(matieresEnseignantProvider);
    final disponible = pourClasse
        ? classe.valueOrNull != null
        : matieres.valueOrNull?.isNotEmpty ?? false;
    return GardeSaisie(
      modifie: _modifie,
      child: Scaffold(
        appBar: barreApp(t('Créer un cours'), accueil: _accueil, actions: [
          if (disponible)
            TextButton(
              onPressed: envoi
                  ? null
                  : () =>
                      _sauvegarder(StatutCours.brouillon, classe.valueOrNull),
              child: Text(t('Brouillon')),
            ),
        ]),
        body: VueAsync(
          valeur: combiner(
              [matieres, classe], () => (matieres.requireValue, classe.value)),
          reessayer: () => ref.invalidate(matieresEnseignantProvider),
          contenu: (d) => (pourClasse ? d.$2 == null : d.$1.isEmpty)
              ? const AucuneMatiere()
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: margesPage(context, haut: 12),
                    children: [
                      if (d.$2 case final c?)
                        BandeauInfo('${c.texte('nom')} · ${c.texte('matiere')}',
                            icone: Icons.groups_rounded)
                      else
                        SelecteurMatiere(
                          matieres: d.$1,
                          valeur: _matiere,
                          onChange: envoi
                              ? null
                              : (v) => setState(() => _matiere = v),
                        ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _titreCtrl,
                        enabled: !envoi,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: t('Titre du cours'),
                          hintText: t('Ex : Chapitre 3 — Les arbres binaires'),
                          prefixIcon: const Icon(Icons.title_rounded),
                        ),
                        validator: Valider.requis,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _contenuCtrl,
                        enabled: !envoi,
                        onChanged: (_) => setState(() {}),
                        minLines: 8,
                        maxLines: 18,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: t('Contenu du cours'),
                          alignLabelWithHint: true,
                        ),
                        validator: Valider.requis,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _chapitreCtrl,
                        enabled: !envoi,
                        maxLength: 120,
                        decoration: InputDecoration(
                          labelText: t('Chapitre (facultatif)'),
                          counterText: '',
                          prefixIcon: const Icon(Icons.bookmark_rounded),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _liensCtrl,
                        enabled: !envoi,
                        minLines: 1,
                        maxLines: 5,
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.multiline,
                        decoration: InputDecoration(
                          labelText: t('Liens (facultatif)'),
                          helperText: t('Une adresse https par ligne.'),
                          prefixIcon: const Icon(Icons.link_rounded),
                        ),
                        validator: (_) => _liens.any((l) =>
                                Uri.tryParse(l)?.scheme != 'https' ||
                                Uri.parse(l).host.isEmpty)
                            ? t('Chaque lien commence par https://')
                            : null,
                      ),
                      const SizedBox(height: 16),
                      SelecteurFichier(
                        fichier: _fichier,
                        actif: !envoi,
                        onChange: (f) => setState(() => _fichier = f),
                      ),
                      const SizedBox(height: 28),
                      GradientButton(
                        label: t('Publier le cours'),
                        icone: Icons.publish_rounded,
                        gradient: AppColors.successGradient,
                        chargement: envoi,
                        onPressed: () => _sauvegarder(StatutCours.publie, d.$2),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _titreCtrl.dispose();
    _contenuCtrl.dispose();
    _chapitreCtrl.dispose();
    _liensCtrl.dispose();
    super.dispose();
  }
}
