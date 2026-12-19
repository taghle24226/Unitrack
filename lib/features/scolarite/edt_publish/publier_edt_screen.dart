import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/matiere_model.dart';
import '../../../models/promo.dart';
import '../../../models/seance.dart';

class PublierEdtScreen extends ConsumerStatefulWidget {
  const PublierEdtScreen({super.key});

  @override
  ConsumerState<PublierEdtScreen> createState() => _PublierEdtScreenState();
}

class _PublierEdtScreenState extends ConsumerState<PublierEdtScreen>
    with SoumissionMixin {
  Promo _promo = Promo.toutes.first;
  int _jour = SemaineType.jourCourant(DateTime.now());

  /// Modifications non publiées. `null` : l'écran montre la version en ligne.
  Semaine? _brouillon;

  /// Recrée le sélecteur pour qu'il revienne à la promotion affichée quand
  /// l'utilisateur renonce à en changer.
  int _annulations = 0;

  Future<void> _changerPromo(Promo promo) async {
    if (_brouillon != null &&
        !await confirmer(
          context,
          titre: 'Abandonner les modifications ?',
          message: 'L\'emploi du temps de ${_promo.label} n\'est pas publié.',
          action: 'Abandonner',
          danger: true,
        )) {
      if (mounted) setState(() => _annulations++);
      return;
    }
    if (!mounted) return;
    setState(() {
      _brouillon = null;
      _promo = promo;
    });
  }

  void _modifier(Semaine actuelle, void Function(List<Seance>) f) =>
      setState(() {
        final copie = {
          for (final e in actuelle.entries) e.key: [...e.value]
        };
        f(copie[_jour]!);
        copie[_jour]!.sort((a, b) => a.heure.compareTo(b.heure));
        _brouillon = copie;
      });

  Future<void> _ajouter(Semaine actuelle) async {
    final seance = await showModalBottomSheet<Seance>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.surfaceColor,
      builder: (_) => FormulaireSeance(
        jour: SemaineType.joursComplets[_jour],
        existantes: actuelle[_jour]!,
        matieres:
            ref.read(matieresPromoProvider(_promo)).valueOrNull ?? const [],
      ),
    );
    if (seance != null && mounted) {
      _modifier(_brouillon ?? actuelle, (s) => s.add(seance));
    }
  }

  Future<void> _publier() async {
    final semaine = _brouillon!;
    final ok = await soumettre(
      () => ref.read(repositoryProvider).publierEdt(_promo, semaine),
      succes: 'Emploi du temps publié',
    );
    if (ok && mounted) setState(() => _brouillon = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(matieresPromoProvider(_promo));
    return GardeSaisie(
      modifie: _brouillon != null,
      child: Scaffold(
        backgroundColor: context.bgColor,
        appBar:
            barreApp('Emplois du temps', accueil: AppRoutes.dashboardScolarite),
        body: Column(
          children: [
            Padding(
              padding: margesPage(context).copyWith(bottom: 8),
              child: SelecteurPromo(
                key: ValueKey((_promo, _annulations)),
                promo: _promo,
                onChange: envoi ? null : _changerPromo,
              ),
            ),
            Expanded(
              child: VueAsync(
                valeur: ref.watch(edtPromoProvider(_promo)),
                reessayer: () => ref.invalidate(edtPromoProvider(_promo)),
                contenu: (edt) => _page(_brouillon ??
                    SemaineType.depuisCreneaux(edt?.creneaux ?? const [])),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _page(Semaine semaine) {
    final seances = semaine[_jour]!;
    return ListView(
      padding: margesPage(context),
      children: [
        SelecteurJours(
          jour: _jour,
          semaine: semaine,
          onChange: (j) => setState(() => _jour = j),
        ),
        const SizedBox(height: 14),
        TitreJour(
          jour: _jour,
          nombre: seances.length,
          action: TextButton.icon(
            onPressed: envoi ? null : () => _ajouter(semaine),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Ajouter'),
          ),
        ),
        const SizedBox(height: 10),
        if (seances.isEmpty)
          const EtatVide(
              icone: Icons.event_note_rounded, titre: 'Aucune séance ce jour'),
        for (final s in seances)
          CarteSeance(
            seance: s,
            action: IconButton(
              tooltip: 'Retirer ${s.matiere} de ${s.heure}',
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.danger),
              onPressed:
                  envoi ? null : () => _modifier(semaine, (l) => l.remove(s)),
            ),
          ),
        const SizedBox(height: 16),
        if (_brouillon != null) ...[
          const BandeauInfo(
            'Modifications non publiées : les étudiants voient encore l\'ancienne version.',
            couleur: AppColors.amber,
          ),
          const SizedBox(height: 12),
        ],
        GradientButton(
          label: 'Publier l\'emploi du temps',
          icone: Icons.publish_rounded,
          chargement: envoi,
          onPressed: _brouillon == null ? null : _publier,
        ),
      ],
    );
  }
}

class FormulaireSeance extends StatefulWidget {
  final String jour;
  final List<Seance> existantes;
  final List<MatiereModel> matieres;

  const FormulaireSeance({
    super.key,
    required this.jour,
    required this.existantes,
    required this.matieres,
  });

  @override
  State<FormulaireSeance> createState() => _FormulaireSeanceState();
}

class _FormulaireSeanceState extends State<FormulaireSeance> {
  static const _types = ['Cours', 'TD', 'TP', 'Examen'];

  final _cle = GlobalKey<FormState>();
  final _libelle = TextEditingController();
  final _salle = TextEditingController();

  /// Vide : séance hors matière (conférence, réunion…).
  late String _matiereId = widget.matieres.firstOrNull?.id ?? '';
  String _type = 'Cours';
  int _couleur = 0;
  TimeOfDay _debut = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _fin = const TimeOfDay(hour: 9, minute: 30);
  String? _erreur;

  static String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _choisir(bool debut) async {
    final heure = await showTimePicker(
      context: context,
      initialTime: debut ? _debut : _fin,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (heure == null || !mounted) return;
    setState(() {
      debut ? _debut = heure : _fin = heure;
      _erreur = null;
    });
  }

  void _valider() {
    if (!_cle.currentState!.validate()) return;
    final matiere =
        widget.matieres.where((m) => m.id == _matiereId).firstOrNull;
    final seance = Seance(
      heure: _fmt(_debut),
      fin: _fmt(_fin),
      matiere: matiere?.nom ?? _libelle.text.trim(),
      matiereId: matiere?.id ?? '',
      salle: _salle.text.trim(),
      type: _type,
      colorIdx: _couleur,
    );
    if (seance.fin.compareTo(seance.heure) <= 0) {
      setState(
          () => _erreur = 'L\'heure de fin doit suivre l\'heure de début.');
      return;
    }
    final conflit = widget.existantes.where(seance.chevauche).firstOrNull;
    if (conflit != null) {
      setState(() => _erreur = 'Cette séance chevauche ${conflit.matiere} '
          '(${conflit.heure} – ${conflit.fin}).');
      return;
    }
    Navigator.pop(context, seance);
  }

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
          key: _cle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Ajouter une séance · ${widget.jour}',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor)),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _matiereId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Matière'),
                items: [
                  for (final m in widget.matieres)
                    DropdownMenuItem(
                        value: m.id,
                        child: Text(m.nom, overflow: TextOverflow.ellipsis)),
                  const DropdownMenuItem(value: '', child: Text('Autre…')),
                ],
                onChanged: (v) => setState(() => _matiereId = v!),
              ),
              if (_matiereId.isEmpty) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _libelle,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Intitulé'),
                  validator: Valider.requis,
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _salle,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Salle', hintText: 'Ex : Amphi A'),
                validator: Valider.requis,
              ),
              const SizedBox(height: 14),
              ChoixPastilles<String>(
                options: [for (final t in _types) (t, t)],
                valeur: _type,
                onChange: (t) => setState(() => _type = t),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _heure('Début', _debut, () => _choisir(true)),
                  const SizedBox(width: 12),
                  _heure('Fin', _fin, () => _choisir(false)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  for (final (i, c) in AppColors.moduleColors.indexed)
                    IconButton(
                      tooltip: 'Couleur ${i + 1}',
                      isSelected: i == _couleur,
                      onPressed: () => setState(() => _couleur = i),
                      icon: Icon(
                          i == _couleur
                              ? Icons.check_circle_rounded
                              : Icons.circle_rounded,
                          size: 28,
                          color: c),
                    ),
                ],
              ),
              if (_erreur != null) ...[
                const SizedBox(height: 8),
                BandeauErreur(_erreur!),
              ],
              const SizedBox(height: 18),
              GradientButton(
                  label: 'Ajouter la séance',
                  icone: Icons.add_rounded,
                  onPressed: _valider),
            ],
          ),
        ),
      );

  Widget _heure(String label, TimeOfDay valeur, VoidCallback onTap) => Expanded(
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.schedule_rounded, size: 18),
          label: Text('$label : ${_fmt(valeur)}'),
        ),
      );

  @override
  void dispose() {
    _libelle.dispose();
    _salle.dispose();
    super.dispose();
  }
}
