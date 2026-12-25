import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/edt_widgets.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/matiere_model.dart';
import '../../../models/promo.dart';
import '../../../models/seance.dart';
import '../../../models/fiche.dart';
import '../../../services/conflits_edt.dart';
import '../../examens/examens.dart';

class PublierEdtScreen extends ConsumerStatefulWidget {
  /// Sélection à l'ouverture, depuis un conflit signalé sur l'accueil.
  final Promo? promo;
  final int? jour;
  final List<Promo> promos;
  const PublierEdtScreen(
      {super.key, required this.promos, this.promo, this.jour});

  @override
  ConsumerState<PublierEdtScreen> createState() => _PublierEdtScreenState();
}

class _PublierEdtScreenState extends ConsumerState<PublierEdtScreen>
    with SoumissionMixin {
  late Promo _promo = widget.promos.contains(widget.promo)
      ? widget.promo!
      : widget.promos.first;
  late int _jour = switch (widget.jour) {
    final j? when j >= 0 && j < 7 => j,
    _ => ref
        .read(calendrierProvider)
        .jourCourant(ref.read(maintenantLocalProvider)()),
  };

  /// Modifications non publiées. `null` : l'écran montre la version en ligne.
  Semaine? _brouillon;

  /// Recrée le sélecteur pour qu'il revienne à la promotion affichée quand
  /// l'utilisateur renonce à en changer.
  int _annulations = 0;

  Future<void> _changerPromo(Promo promo) async {
    if (_brouillon != null &&
        !await confirmer(
          context,
          titre: t('Abandonner les modifications ?'),
          message: t('L\'emploi du temps de {label} n\'est pas publié.',
              {'label': _promo.label}),
          action: t('Abandonner'),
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

  void _modifier(Semaine actuelle, void Function(Semaine) f) => setState(() {
        final copie = {
          for (final e in actuelle.entries) e.key: [...e.value]
        };
        f(copie);
        for (final l in copie.values) {
          l.sort((a, b) => a.heure.compareTo(b.heure));
        }
        _brouillon = copie;
      });

  /// Ajoute une séance, ou modifie [avant] en gardant son identifiant : les
  /// agendas déjà exportés la déplacent au lieu d'en créer une seconde.
  Future<void> _editer(Semaine actuelle, [Seance? avant]) async {
    final jour = _jour;
    final r = await ouvrirPanneau<(int, Seance)>(
      context,
      (_) => FormulaireSeance(
        jour: jour,
        calendrier: ref.read(calendrierProvider),
        semaine: actuelle,
        initiale: avant,
        jours: {...ref.read(calendrierProvider).joursOuvres, jour}.toList()
          ..sort(),
        salles: [
          for (final s in ref.read(structuresProvider).valueOrNull ??
              const <Structure>[])
            if (s.type == 'salle' && s.active) s.nom,
        ],
        matieres:
            ref.read(matieresPromoProvider(_promo)).valueOrNull ?? const [],
      ),
    );
    if (r == null || !mounted) return;
    _modifier(_brouillon ?? actuelle, (s) {
      if (avant != null) s[jour]!.removeWhere((x) => x.id == avant.id);
      s[r.$1]!.add(r.$2);
    });
    setState(() => _jour = r.$1);
  }

  /// Conflits de [semaine] avec les autres promotions, tels qu'ils seraient
  /// une fois publiée. `null` si les autres plannings ne sont pas chargés.
  List<ConflitEdt>? _conflits(Semaine semaine) {
    final autres = ref.watch(semainesProvider).valueOrNull;
    final matieres = ref.watch(toutesLesMatieresProvider).valueOrNull;
    if (autres == null || matieres == null) return null;
    return [
      for (final c in detecterConflits({...autres, _promo.id: semaine},
          matieres, ref.watch(calendrierProvider)))
        if (c.concerne(_promo.id)) c,
    ];
  }

  /// Examens annoncés que la nouvelle semaine gênerait.
  List<Fiche> _examensGenes(Semaine semaine) => examensGenes(
      _promo.id,
      semaine,
      ref.read(examensProvider).valueOrNull ?? const [],
      ref.read(calendrierProvider),
      ref.read(horlogeProvider)());

  Future<void> _publier(List<ConflitEdt>? conflits) async {
    final semaine = _brouillon!;
    final examens = _examensGenes(semaine);
    if (examens.isNotEmpty &&
        !await confirmer(
          context,
          titre: tn(examens.length, '{n} examen tombe pendant un cours',
              '{n} examens tombent pendant un cours'),
          message: [
            for (final e in examens.take(5))
              '${e.texte('matiere')} · ${horaireExamen(e, ref)}',
            t('Si les cours s\'arrêtent pendant les examens, suspendez la période dans les réglages.'),
          ].join('\n\n'),
          action: t('Continuer'),
          danger: true,
        )) {
      return;
    }
    if (!mounted) return;
    if (conflits == null) {
      if (!await confirmer(
        context,
        titre: t('Publier sans vérification ?'),
        message: t('Les autres plannings ne sont pas chargés : les conflits '
            'de salle et d\'enseignant n\'ont pas pu être vérifiés.'),
        action: t('Publier quand même'),
        danger: true,
      )) {
        return;
      }
    } else if (conflits.isNotEmpty &&
        !await confirmer(
          context,
          titre: tn(
              conflits.length, '{n} conflit détecté', '{n} conflits détectés'),
          message: [
            for (final c in conflits.take(5))
              '${titreConflit(c)}\n${detailConflit(c)}',
            if (conflits.length > 5)
              t('et {n} autres', {'n': conflits.length - 5}),
          ].join('\n\n'),
          action: t('Publier quand même'),
          danger: true,
        )) {
      return;
    }
    if (!mounted) return;
    final ok = await soumettre(
      () => ref.read(repositoryProvider).publierEdt(_promo, semaine),
      succes: t('Emploi du temps publié'),
    );
    if (ok && mounted) setState(() => _brouillon = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(matieresPromoProvider(_promo));
    ref.watch(structuresProvider);
    ref.watch(examensProvider);
    return GardeSaisie(
      modifie: _brouillon != null,
      child: Scaffold(
        appBar: barreApp(t('Emplois du temps'),
            accueil: AppRoutes.dashboardScolarite),
        body: Column(
          children: [
            Padding(
              padding: margesPage(context).copyWith(bottom: 8),
              child: SelecteurPromo(
                key: ValueKey((_promo, _annulations)),
                promos: widget.promos,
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
    final conflits = _conflits(semaine);
    String? alerte(Seance s) {
      final c = conflits
          ?.where((c) =>
              (identical(c.a.seance, s) || identical(c.b.seance, s)) &&
              c.a.jour == _jour)
          .firstOrNull;
      return c == null ? null : '${titreConflit(c)}. ${detailConflit(c)}';
    }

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
            onPressed: envoi ? null : () => _editer(semaine),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(t('Ajouter')),
          ),
        ),
        const SizedBox(height: 10),
        if (seances.isEmpty)
          EtatVide(
              icone: Icons.event_note_rounded,
              titre: t('Aucune séance ce jour')),
        for (final s in seances)
          CarteSeance(
            seance: s,
            alerte: alerte(s),
            onTap: envoi ? null : () => _editer(semaine, s),
            action: IconButton(
              tooltip: t('Retirer {matiere} de {heure}',
                  {'matiere': s.matiere, 'heure': s.heure}),
              icon: const Icon(Icons.delete_outline_rounded,
                  color: AppColors.danger),
              onPressed: envoi
                  ? null
                  : () => _modifier(semaine, (w) => w[_jour]!.remove(s)),
            ),
          ),
        const SizedBox(height: 16),
        if (conflits != null && conflits.isNotEmpty) ...[
          BandeauInfo(
            '${tn(conflits.length, '{n} conflit dans la semaine.', '{n} conflits dans la semaine.')} '
            '${[
              for (final j in {for (final c in conflits) c.a.jour}) nomJour(j)
            ].join(', ')}.',
            icone: Icons.warning_amber_rounded,
            couleur: AppColors.danger,
          ),
          const SizedBox(height: 12),
        ],
        if (_brouillon != null) ...[
          BandeauInfo(
            t('Modifications non publiées : les étudiants voient encore l\'ancienne version.'),
            couleur: AppColors.amber,
          ),
          const SizedBox(height: 12),
        ],
        GradientButton(
          label: t('Publier l\'emploi du temps'),
          icone: Icons.publish_rounded,
          chargement: envoi,
          onPressed: _brouillon == null ? null : () => _publier(conflits),
        ),
      ],
    );
  }
}

class FormulaireSeance extends StatefulWidget {
  final int jour;

  /// Jours proposés.
  final List<int> jours;
  final Semaine semaine;

  /// Séance à modifier, `null` pour une nouvelle.
  final Seance? initiale;
  final List<MatiereModel> matieres;

  /// Salles déclarées par l'établissement, proposées pendant la saisie.
  final List<String> salles;
  final CalendrierUniversitaire calendrier;

  const FormulaireSeance({
    super.key,
    required this.jour,
    required this.jours,
    required this.semaine,
    required this.matieres,
    this.calendrier = const CalendrierUniversitaire(),
    this.initiale,
    this.salles = const [],
  });

  @override
  State<FormulaireSeance> createState() => _FormulaireSeanceState();
}

class _FormulaireSeanceState extends State<FormulaireSeance> {
  static const _types = ['Cours', 'TD', 'TP', 'Examen'];

  final _cle = GlobalKey<FormState>();
  late final _avant = widget.initiale;
  late final _libelle = TextEditingController(text: _avant?.matiere);
  late final _salle = TextEditingController(text: _avant?.salle);
  late final _groupe = TextEditingController(text: _avant?.groupe);

  /// Vide : séance hors matière (conférence, réunion…).
  late String _matiereId = _avant == null
      ? widget.matieres.firstOrNull?.id ?? ''
      : widget.matieres.any((m) => m.id == _avant!.matiereId)
          ? _avant!.matiereId
          : '';
  late String _type =
      _types.contains(_avant?.type) ? _avant!.type : _types.first;
  late int _couleur = _avant?.colorIdx ?? 0;
  late int _jour = widget.jour;

  /// Vide : chaque semaine.
  late String _date = _avant?.date ?? '';
  late TimeOfDay _debut = _lire(_avant?.heure, 8, 0);
  late TimeOfDay _fin = _lire(_avant?.fin, 9, 30);

  static TimeOfDay _lire(String? heure, int h, int m) {
    final p = (heure ?? '').split(':').map(int.tryParse).toList();
    return p.length < 2 || p[0] == null || p[1] == null
        ? TimeOfDay(hour: h, minute: m)
        : TimeOfDay(hour: p[0]!, minute: p[1]!);
  }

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

  Future<void> _choisirDate() async {
    final ici = widget.calendrier.aHeureLocale(DateTime.now());
    final avant = DateTime.tryParse(_date);
    final date = await showDatePicker(
      context: context,
      initialDate: avant ?? ici,
      firstDate: avant != null && avant.isBefore(ici) ? avant : ici,
      lastDate: ici.add(const Duration(days: 366)),
    );
    if (date == null || !mounted) return;
    setState(() {
      _date = CalendrierUniversitaire.cleJour(date);
      _jour = date.weekday - 1;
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
      id: _avant?.id ??
          '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
              '${Random().nextInt(1 << 20).toRadixString(36)}',
      date: _date,
      groupe: _groupe.text.trim(),
    );
    if (seance.fin.compareTo(seance.heure) <= 0) {
      setState(
          () => _erreur = t('L\'heure de fin doit suivre l\'heure de début.'));
      return;
    }
    final conflit = widget.semaine[_jour]!
        .where((s) =>
            s.id != _avant?.id &&
            seance.memesEtudiants(s) &&
            seance.chevauche(s, widget.calendrier))
        .firstOrNull;
    if (conflit != null) {
      setState(() => _erreur = t(
              'Cette séance chevauche {matiere} ({heure} – {fin}).', {
            'matiere': conflit.matiere,
            'heure': conflit.heure,
            'fin': conflit.fin
          }));
      return;
    }
    Navigator.pop(context, (_jour, seance));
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
              Text(
                  _avant == null
                      ? t('Ajouter une séance')
                      : t('Modifier la séance'),
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor)),
              const SizedBox(height: 16),
              ChoixPastilles<bool>(
                options: [
                  (false, t('Chaque semaine')),
                  (true, t('Une seule date')),
                ],
                valeur: _date.isNotEmpty,
                onChange: (v) =>
                    v ? _choisirDate() : setState(() => _date = ''),
              ),
              const SizedBox(height: 14),
              if (_date.isEmpty)
                DropdownButtonFormField<int>(
                  initialValue: _jour,
                  decoration: InputDecoration(labelText: t('Jour')),
                  items: [
                    for (final j in {...widget.jours, _jour}.toList()..sort())
                      DropdownMenuItem(value: j, child: Text(nomJour(j))),
                  ],
                  onChanged: (v) => setState(() {
                    _jour = v!;
                    _erreur = null;
                  }),
                )
              else ...[
                OutlinedButton.icon(
                  onPressed: _choisirDate,
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(dateLongue(DateTime.parse(_date))),
                ),
                if (widget.calendrier.fermeture(DateTime.parse(_date))
                    case final motif?) ...[
                  const SizedBox(height: 8),
                  BandeauInfo(
                      t('Les cours hebdomadaires sont suspendus ce jour-là ({motif}). Cette séance aura bien lieu.',
                          {'motif': motif}),
                      couleur: AppColors.amber),
                ],
              ],
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _matiereId,
                isExpanded: true,
                decoration: InputDecoration(labelText: t('Matière')),
                items: [
                  for (final m in widget.matieres)
                    DropdownMenuItem(
                        value: m.id,
                        child: Text(m.nom, overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: '', child: Text(t('Autre…'))),
                ],
                onChanged: (v) => setState(() => _matiereId = v!),
              ),
              if (_matiereId.isEmpty) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _libelle,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: t('Intitulé')),
                  validator: Valider.requis,
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _salle,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                    labelText: t('Salle'), hintText: t('Ex : Amphi A')),
                validator: Valider.requis,
              ),
              if (widget.salles.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final s in widget.salles.take(12))
                    ActionChip(
                        label: Text(s),
                        onPressed: () => setState(() => _salle.text = s)),
                ]),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _groupe,
                maxLength: 40,
                decoration: InputDecoration(
                    labelText: t('{champ} (facultatif)', {
                      'champ': t('Groupe'),
                    }),
                    helperText: t('Vide pour toute la promotion.'),
                    counterText: ''),
              ),
              const SizedBox(height: 14),
              ChoixPastilles<String>(
                options: [for (final v in _types) (v, typeSeance(v))],
                valeur: _type,
                onChange: (v) => setState(() => _type = v),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _heure(t('Début'), _debut, () => _choisir(true)),
                  const SizedBox(width: 12),
                  _heure(t('Fin'), _fin, () => _choisir(false)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                children: [
                  for (final (i, c) in AppColors.moduleColors.indexed)
                    IconButton(
                      tooltip: t('Couleur {i}', {'i': i + 1}),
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
                  label: _avant == null
                      ? t('Ajouter la séance')
                      : t('Modifier la séance'),
                  icone:
                      _avant == null ? Icons.add_rounded : Icons.check_rounded,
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
    _groupe.dispose();
    super.dispose();
  }
}
