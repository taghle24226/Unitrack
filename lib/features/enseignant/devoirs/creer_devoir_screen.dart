import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/langue.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/devoir_model.dart';
import '../../../models/matiere_model.dart';
import '../../auth/providers/session_provider.dart';
import '../cours/creer_cours_screen.dart' show AucuneMatiere;

class CreerDevoirScreen extends ConsumerStatefulWidget {
  const CreerDevoirScreen({super.key});

  @override
  ConsumerState<CreerDevoirScreen> createState() => _CreerDevoirScreenState();
}

class _CreerDevoirScreenState extends ConsumerState<CreerDevoirScreen>
    with SoumissionMixin {
  final _formKey = GlobalKey<FormState>();
  final _titreCtrl = TextEditingController();
  final _consigneCtrl = TextEditingController();
  String? _matiere;
  String _typeNote = 'tp';
  late DateTime _deadline = _finDeJournee(DateTime.now(), jours: 7);
  FichierChoisi? _fichier;
  bool _enregistre = false;

  bool get _modifie =>
      !_enregistre &&
      (_titreCtrl.text.isNotEmpty ||
          _consigneCtrl.text.isNotEmpty ||
          _fichier != null);

  /// La date limite comprend toute la journée choisie.
  static DateTime _finDeJournee(DateTime d, {int jours = 0}) =>
      DateTime(d.year, d.month, d.day + jours, 23, 59);

  Future<void> _choisirDate() async {
    final maintenant = DateTime.now();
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

  Future<void> _publier(List<MatiereModel> matieres) async {
    if (!_formKey.currentState!.validate()) return;
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    if (uid == null) return;
    final matiere = matieres.firstWhere((m) => m.id == _matiere);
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
        matiereId: matiere.id,
        coursId: '',
        titre: _titreCtrl.text.trim(),
        consigne: _consigneCtrl.text.trim(),
        fichierConsigne: url,
        deadline: _deadline,
        typeNote: _typeNote,
        enseignantId: uid,
        promoId: matiere.promoId,
        createdAt: DateTime.now(),
      )),
      succes: t('Devoir publié'),
    );
    if (!ok || !mounted) return;
    setState(() => _enregistre = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.retour(AppRoutes.dashboardEnseignant);
    });
  }

  @override
  Widget build(BuildContext context) => GardeSaisie(
        modifie: _modifie,
        child: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: barreApp(t('Créer un devoir'),
              accueil: AppRoutes.dashboardEnseignant, verre: true),
          body: VueAsync(
            valeur: ref.watch(matieresEnseignantProvider),
            reessayer: () => ref.invalidate(matieresEnseignantProvider),
            contenu: (liste) =>
                liste.isEmpty ? const AucuneMatiere() : _formulaire(liste),
          ),
        ),
      );

  Widget _formulaire(List<MatiereModel> liste) => Form(
        key: _formKey,
        child: ListView(
          padding: margesPage(context, haut: 12, sousBarre: true),
          children: [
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
              onPressed: () => _publier(liste),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    _titreCtrl.dispose();
    _consigneCtrl.dispose();
    super.dispose();
  }
}
