import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/matiere_model.dart';
import '../../../models/note_model.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';
import '../../../services/periode_notes.dart';
import '../cours/creer_cours_screen.dart' show AucuneMatiere;

class SaisirNotesScreen extends ConsumerStatefulWidget {
  final String? matiereId;
  const SaisirNotesScreen({super.key, this.matiereId});

  @override
  ConsumerState<SaisirNotesScreen> createState() => _SaisirNotesScreenState();
}

class _SaisirNotesScreenState extends ConsumerState<SaisirNotesScreen>
    with SoumissionMixin {
  late String? _matiereId = widget.matiereId;
  String _type = 'td';
  late String _annee = ref.read(anneeEnCoursProvider);

  /// Anciennes notes sans année retenues pour [_annee], par étudiant.
  Map<String, NoteModel> _reprises = const {};

  /// Saisies non enregistrées, par étudiant. Les autres lignes suivent la base.
  final _saisies = <String, String>{};
  int _annulations = 0;

  Future<bool> _abandonner() async =>
      _saisies.isEmpty ||
      await confirmer(
        context,
        titre: t('Abandonner les notes saisies ?'),
        message: t('Elles n\'ont pas encore été enregistrées.'),
        action: t('Abandonner'),
        danger: true,
      );

  Future<void> _changer(void Function() changement) async {
    final accord = await _abandonner();
    if (!mounted) return;
    if (!accord) return setState(() => _annulations++);
    setState(() {
      _saisies.clear();
      changement();
    });
  }

  Future<void> _enregistrer() async {
    final notes = <String, double?>{};
    for (final MapEntry(key: uid, value: texte) in _saisies.entries) {
      final note = Valider.note(texte);
      if (texte.trim().isNotEmpty && note == null) {
        afficherMessage(
            context, t('Corrigez les notes en rouge : elles vont de 0 à 20.'),
            erreur: true);
        return;
      }
      notes[uid] = note;
    }
    final ok = await soumettre(
      () => ref.read(repositoryProvider).enregistrerNotes(
          _matiereId!, _type, notes,
          annee: _annee, reprises: _reprises),
      succes: t('Notes enregistrées'),
    );
    if (ok && mounted) setState(_saisies.clear);
  }

  static double? _valeur(NoteModel? n, String type) => switch (type) {
        'td' => n?.td,
        'tp' => n?.tp,
        _ => n?.examen,
      };

  @override
  Widget build(BuildContext context) => GardeSaisie(
        modifie: _saisies.isNotEmpty,
        child: Scaffold(
          appBar: barreApp(t('Saisir les notes'),
              accueil: AppRoutes.dashboardEnseignant),
          body: VueAsync(
            valeur: ref.watch(matieresEnseignantProvider),
            reessayer: () => ref.invalidate(matieresEnseignantProvider),
            contenu: (liste) {
              if (liste.isEmpty) return const AucuneMatiere();
              final matiere =
                  liste.where((m) => m.id == _matiereId).firstOrNull ??
                      liste.first;
              _matiereId = matiere.id;
              if (!matiere.aTP && _type == 'tp') _type = 'td';
              return _page(liste, matiere);
            },
          ),
        ),
      );

  Widget _page(List<MatiereModel> liste, MatiereModel matiere) {
    final promo = Promo.depuisId(matiere.promoId);
    final etudiants = promo == null
        ? const AsyncData(<UserModel>[])
        : ref.watch(etudiantsPromoProvider(promo));
    final notes = ref.watch(notesMatiereProvider(matiere.id));
    return Column(
      children: [
        Padding(
          padding: margesPage(context).copyWith(bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelecteurMatiere(
                // Le champ revient à la matière en cours si l'on annule.
                key: ValueKey((matiere.id, _annulations)),
                matieres: liste,
                valeur: matiere.id,
                onChange: envoi ? null : (v) => _changer(() => _matiereId = v),
              ),
              const SizedBox(height: 12),
              ChoixPastilles<String>(
                options: [
                  ('td', 'TD'),
                  if (matiere.aTP) ('tp', 'TP'),
                  ('examen', t('Examen')),
                ],
                valeur: _type,
                onChange: envoi ? null : (v) => _changer(() => _type = v),
              ),
              const SizedBox(height: 4),
              // L'année précédente reste ouverte : un rattrapage de septembre
              // appartient à l'année qui vient de finir.
              ChoixPastilles<String>(
                options: [
                  for (final a in [
                    ref.watch(anneeEnCoursProvider),
                    Semestre.anneePrecedente(ref.watch(anneeEnCoursProvider)),
                  ])
                    (a, a),
                ],
                valeur: _annee,
                onChange: envoi ? null : (v) => _changer(() => _annee = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: VueAsync(
            valeur: combiner([etudiants, notes],
                () => (etudiants.requireValue, notes.requireValue)),
            reessayer: () {
              if (promo != null) ref.invalidate(etudiantsPromoProvider(promo));
              ref.invalidate(notesMatiereProvider(matiere.id));
            },
            contenu: (donnees) {
              final (inscrits, existantes) = donnees;
              if (inscrits.isEmpty) {
                return EtatVide(
                  icone: Icons.groups_rounded,
                  titre: t('Aucun étudiant inscrit'),
                  message:
                      t('Les étudiants apparaîtront ici dès leur inscription.'),
                );
              }
              final (:retenues, :ambigues) = notesDePeriode(existantes, _annee);
              final parEtudiant = {
                for (final n in retenues.values) n.etudiantId: n,
              };
              _reprises = {
                for (final n in retenues.values)
                  if (n.anneeUniv.isEmpty) n.etudiantId: n,
              };
              final aConfirmer = {for (final n in ambigues) n.etudiantId: n};
              return Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      padding: margesPage(context).copyWith(bottom: 8),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: inscrits.length,
                      itemBuilder: (_, i) {
                        final e = inscrits[i];
                        final valeur = _valeur(parEtudiant[e.uid], _type);
                        return _LigneSaisie(
                          key: ValueKey((matiere.id, _type, _annee, e.uid)),
                          etudiant: e,
                          enregistree: valeur,
                          ancienne: _valeur(aConfirmer[e.uid], _type),
                          saisie: _saisies[e.uid],
                          dernier: i == inscrits.length - 1,
                          actif: !envoi,
                          onChange: (t) => setState(() => _saisies[e.uid] = t),
                        );
                      },
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: GradientButton(
                        label: _saisies.isEmpty
                            ? t('Enregistrer les notes')
                            : tn(_saisies.length, 'Enregistrer {n} note',
                                'Enregistrer {n} notes'),
                        icone: Icons.save_rounded,
                        chargement: envoi,
                        onPressed: _saisies.isEmpty ? null : _enregistrer,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LigneSaisie extends StatefulWidget {
  final UserModel etudiant;
  final double? enregistree;

  /// Note sans année, à confirmer par une nouvelle saisie.
  final double? ancienne;
  final String? saisie;
  final bool dernier, actif;
  final ValueChanged<String> onChange;

  const _LigneSaisie({
    super.key,
    required this.etudiant,
    required this.enregistree,
    required this.ancienne,
    required this.saisie,
    required this.dernier,
    required this.actif,
    required this.onChange,
  });

  @override
  State<_LigneSaisie> createState() => _LigneSaisieState();
}

class _LigneSaisieState extends State<_LigneSaisie> {
  late final _ctrl = TextEditingController(text: _texte);

  String get _texte => widget.saisie ?? _fmt(widget.enregistree);

  static String _fmt(double? n) => n == null
      ? ''
      : n == n.roundToDouble()
          ? n.toStringAsFixed(0)
          : '$n';

  @override
  void didUpdateWidget(_LigneSaisie ancien) {
    super.didUpdateWidget(ancien);
    if (_ctrl.text != _texte) _ctrl.text = _texte;
  }

  @override
  Widget build(BuildContext context) {
    final note = Valider.note(_texte);
    final invalide = _texte.trim().isNotEmpty && note == null;
    final couleur = invalide
        ? AppColors.danger
        : note == null
            ? null
            : AppColors.noteColor(note);
    return Carte(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      bordure: couleur?.withAlpha(120),
      child: Row(
        children: [
          Avatar(widget.etudiant.nomComplet),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.etudiant.nomComplet,
                    style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                        color: context.textPrimaryColor)),
                if (widget.ancienne != null)
                  Text(
                      t(
                          'Ancienne note sans année : {note}. Ressaisissez-la '
                          'si elle est de cette année.',
                          {'note': _fmt(widget.ancienne)}),
                      style: TextStyle(
                          fontSize: 12, color: context.encre(AppColors.amber))),
              ],
            ),
          ),
          SizedBox(
            width: 96,
            child: Semantics(
              label: t('Note sur 20 de {nomComplet}',
                  {'nomComplet': widget.etudiant.nomComplet}),
              child: TextField(
                controller: _ctrl,
                enabled: widget.actif,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: widget.dernier
                    ? TextInputAction.done
                    : TextInputAction.next,
                textAlign: TextAlign.center,
                onChanged: widget.onChange,
                decoration: InputDecoration(
                  hintText: '—',
                  suffixText: '/20',
                  isDense: true,
                  errorText: invalide ? '0 à 20' : null,
                ),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: couleur == null ? null : context.encre(couleur)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }
}
