import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/devoir_model.dart';
import '../../../models/fiche.dart';
import '../../../models/matiere_model.dart';
import '../../auth/providers/session_provider.dart';
import '../cours/creer_cours_screen.dart' show AucuneMatiere;

class CreerDevoirScreen extends ConsumerStatefulWidget {
  /// Classe destinataire, vide pour toute la promotion.
  final String classeId;
  const CreerDevoirScreen({super.key, this.classeId = ''});

  @override
  ConsumerState<CreerDevoirScreen> createState() => _CreerDevoirScreenState();
}

class _CreerDevoirScreenState extends ConsumerState<CreerDevoirScreen>
    with SoumissionMixin {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _consigneCtrl = TextEditingController();
  final _chapitreCtrl = TextEditingController();
  final _criteresCtrl = TextEditingController();
  String? _matiere;
  String _typeNote = 'tp';
  late DateTime _deadline =
      _finDeJournee(ref.read(maintenantLocalProvider)(), jours: 7);
  FichierChoisi? _fichier;
  bool _enregistre = false;

  bool get _modifie =>
      !_enregistre &&
      (_titreCtrl.text.isNotEmpty ||
          _consigneCtrl.text.isNotEmpty ||
          _fichier != null);

  /// La date limite comprend toute la journée choisie, à l'heure de
  /// l'établissement.
  DateTime _finDeJournee(DateTime d, {int jours = 0}) => tz.TZDateTime(
      ref.read(calendrierProvider).lieu,
      d.year,
      d.month,
      d.day + jours,
      23,
      59);

  Future<void> _choisirDate() async {
    final maintenant = ref.read(maintenantLocalProvider)();
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: maintenant,
      lastDate: maintenant.add(const Duration(days: 365)),
    );
    if (date != null && mounted) {
      setState(() => _deadline = _finDeJournee(date));
    }
  }

  /// « Clarté ; 5 », un critère par ligne. `null` si une ligne est illisible.
  List<Critere>? get _criteres {
    final l = <Critere>[];
    for (final ligne in _criteresCtrl.text.split('\n')) {
      if (ligne.trim().isEmpty) continue;
      final m = RegExp(r'^(.+?)\s*[;:]\s*(\d+(?:[.,]\d+)?)\s*$')
          .firstMatch(ligne.trim());
      final sur = double.tryParse((m?[2] ?? '').replaceAll(',', '.'));
      if (m == null || sur == null || sur <= 0) return null;
      l.add(Critere(m[1]!.trim(), sur));
    }
    return l;
  }

  String get _accueil => widget.classeId.isEmpty
      ? AppRoutes.dashboardEnseignant
      : '${AppRoutes.classesEnseignant}/${widget.classeId}';

  Future<void> _publier(List<MatiereModel> matieres, Fiche? classe) async {
    if (!_formKey.currentState!.validate()) return;
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    if (uid == null) return;
    final (matiereId, promoId) = classe != null
        ? (classe.texte('matiereId'), classe.texte('promoId'))
        : (_matiere!, matieres.firstWhere((m) => m.id == _matiere).promoId);
    final repo = ref.read(repositoryProvider);
    String? url;
    final ok = await soumettre(
      avant: () async {
        if (_fichier == null) return;
        url = await repo.envoyerFichier(
            dossier: 'devoirs',
            uid: uid,
            octets: _fichier!.octets,
            nom: _fichier!.nom);
      },
      () => repo.creerDevoir(DevoirModel(
        id: '',
        matiereId: matiereId,
        classeId: widget.classeId,
        chapitre: _chapitreCtrl.text.trim(),
        criteres: _criteres ?? const [],
        coursId: '',
        titre: _titreCtrl.text.trim(),
        consigne: _consigneCtrl.text.trim(),
        fichierConsigne: url,
        deadline: _deadline,
        typeNote: _typeNote,
        enseignantId: uid,
        promoId: promoId,
        createdAt: DateTime.now(),
      )),
      succes: t('Devoir publié'),
    );
    if (!ok || !mounted) return;
    setState(() => _enregistre = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.retour(_accueil);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pourClasse = widget.classeId.isNotEmpty;
    final matieres = ref.watch(matieresEnseignantProvider);
    final classe = pourClasse
        ? ref.watch(classeProvider(widget.classeId))
        : const AsyncData<Fiche?>(null);
    return GardeSaisie(
      modifie: _modifie,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: barreApp(t('Créer un devoir'), accueil: _accueil, verre: true),
        body: VueAsync(
          valeur: combiner(
              [matieres, classe], () => (matieres.requireValue, classe.value)),
          reessayer: () => ref.invalidate(matieresEnseignantProvider),
          contenu: (d) => (pourClasse ? d.$2 == null : d.$1.isEmpty)
              ? const AucuneMatiere()
              : _formulaire(d.$1, d.$2),
        ),
      ),
    );
  }

  Widget _formulaire(List<MatiereModel> liste, Fiche? classe) => Form(
        key: _formKey,
        child: ListView(
          padding: margesPage(context, haut: 12, sousBarre: true),
          children: [
            if (classe != null)
              BandeauInfo('${classe.texte('nom')} · ${classe.texte('matiere')}',
                  icone: Icons.groups_rounded)
            else
              SelecteurMatiere(
                matieres: liste,
                valeur: _matiere,
                onChange: envoi ? null : (v) => setState(() => _matiere = v),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titreCtrl,
              enabled: !envoi,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: t('Titre du devoir'),
                hintText: t('Ex : TP 3 — Tri rapide'),
                prefixIcon: const Icon(Icons.assignment_rounded),
              ),
              validator: Valider.requis,
            ),
            const SizedBox(height: 16),
            Text(t('Type de note'),
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondaryColor)),
            const SizedBox(height: 6),
            ChoixPastilles<String>(
              options: [('td', 'TD'), ('tp', 'TP'), ('examen', t('Examen'))],
              valeur: _typeNote,
              onChange: envoi ? null : (v) => setState(() => _typeNote = v),
            ),
            const SizedBox(height: 16),
            Carte(
              onTap: envoi ? null : _choisirDate,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.calendar_today_rounded,
                      color: context.accent, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t('Date limite de rendu'),
                            style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondaryColor)),
                        Text(dateHeure(_deadline),
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: context.textPrimaryColor)),
                      ],
                    ),
                  ),
                  Icon(Icons.edit_rounded,
                      size: 18, color: context.textHintColor),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _consigneCtrl,
              enabled: !envoi,
              onChanged: (_) => setState(() {}),
              minLines: 5,
              maxLines: 14,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: t('Consigne'),
                hintText: t('Décrivez le travail à effectuer…'),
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
              controller: _criteresCtrl,
              enabled: !envoi,
              minLines: 2,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: t('Grille de correction (facultatif)'),
                helperText: t(
                    'Un critère par ligne, avec ses points. Exemple : Clarté ; 5'),
                helperMaxLines: 2,
                alignLabelWithHint: true,
              ),
              validator: (_) => _criteres == null
                  ? t('Écrivez chaque ligne ainsi : Clarté ; 5')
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
              label: t('Publier le devoir'),
              icone: Icons.send_rounded,
              gradient: AppColors.accentGradient,
              chargement: envoi,
              onPressed: () => _publier(liste, classe),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    _titreCtrl.dispose();
    _consigneCtrl.dispose();
    _chapitreCtrl.dispose();
    _criteresCtrl.dispose();
    super.dispose();
  }
}
