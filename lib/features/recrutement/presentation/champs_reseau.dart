import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../services/auth_service.dart';
import '../domain/disciplines.dart';
import '../domain/reseau.dart';

// Saisies propres au recrutement : disciplines, créneaux et dates exclues.

ChampLibre champDisciplines(String cle, String label, List<String> initiale,
        {int max = 12, bool requis = true, String? aide}) =>
    ChampLibre(cle, label,
        requis: requis,
        aide: aide,
        initiale: initiale,
        verifier: (v) => requis && (v as List).isEmpty
            ? t('Choisissez au moins une discipline.')
            : null,
        dessiner: (v, changer) => ChoixDisciplines(
            valeur: (v as List?)?.cast() ?? const [],
            max: max,
            changer: changer));

ChampLibre champPlages(String cle, String label, List<Object?> initiale,
        {bool requis = true,
        String? aide,
        Future<List<Map<String, dynamic>>> Function()? suggerer}) =>
    ChampLibre(cle, label,
        requis: requis,
        aide: aide,
        initiale: initiale,
        verifier: (v) => requis && (v as List).isEmpty
            ? t('Ajoutez au moins un créneau.')
            : null,
        dessiner: (v, changer) => EditeurPlages(valeur: [
              for (final p in (v as List?) ?? const [])
                Map<String, dynamic>.from(p as Map),
            ], suggerer: suggerer, changer: changer));

ChampLibre champDates(String cle, String label, List<String> initiale,
        {String? aide}) =>
    ChampLibre(cle, label,
        requis: false,
        aide: aide,
        initiale: initiale,
        dessiner: (v, changer) => ChoixDates(
            valeur: (v as List?)?.cast() ?? const [], changer: changer));

/// Référentiel commun, cherché en français, en arabe ou en anglais.
class ChoixDisciplines extends StatefulWidget {
  final List<String> valeur;
  final int max;
  final ValueChanged<Object?>? changer;
  const ChoixDisciplines(
      {super.key, required this.valeur, required this.max, this.changer});

  @override
  State<ChoixDisciplines> createState() => _ChoixDisciplinesState();
}

class _ChoixDisciplinesState extends State<ChoixDisciplines> {
  final _texte = TextEditingController();

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saisie = _texte.text.trim();
    final plein = widget.valeur.length >= widget.max;
    final proposees = [
      for (final d in disciplines)
        if (!widget.valeur.contains(d.id) &&
            (saisie.isEmpty ? d.estDomaine : d.correspond(saisie)))
          d,
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.valeur.isNotEmpty)
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final id in widget.valeur)
            InputChip(
              label: Text(nomDiscipline(id)),
              deleteButtonTooltipMessage: t('Retirer'),
              onDeleted: widget.changer == null
                  ? null
                  : () => widget.changer!([
                        for (final x in widget.valeur)
                          if (x != id) x,
                      ]),
            ),
        ]),
      if (plein)
        Text(t('{n} disciplines au plus.', {'n': widget.max}),
            style: TextStyle(fontSize: 12, color: context.textSecondaryColor))
      else ...[
        TextField(
          controller: _texte,
          enabled: widget.changer != null,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: t('Chercher une discipline'),
            prefixIcon: const Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 8),
        if (proposees.isEmpty)
          Text(t('Aucune discipline trouvée. Essayez un mot plus général.'),
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor))
        else
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final d in proposees.take(12))
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: Text(d.nom),
                onPressed: widget.changer == null
                    ? null
                    : () {
                        _texte.clear();
                        widget.changer!([...widget.valeur, d.id]);
                      },
              ),
          ]),
      ],
    ]);
  }
}

/// Créneaux de chaque semaine ou d'une seule date.
class EditeurPlages extends StatefulWidget {
  final List<Map<String, dynamic>> valeur;

  /// Heures libres trouvées dans l'agenda privé. Rien n'est ajouté sans choix.
  final Future<List<Map<String, dynamic>>> Function()? suggerer;
  final ValueChanged<Object?>? changer;
  const EditeurPlages(
      {super.key, required this.valeur, this.suggerer, this.changer});

  @override
  State<EditeurPlages> createState() => _EditeurPlagesState();
}

class _EditeurPlagesState extends State<EditeurPlages> {
  bool _semaine = true, _cherche = false;
  final _jours = <int>{};
  String? _date, _message;
  String _debut = '08:00', _fin = '10:00';
  List<Map<String, dynamic>>? _libres;

  static final _heures = [
    for (var m = 6 * 60; m < 24 * 60; m += 15)
      '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}',
  ];

  static String _signe(Map<String, dynamic> p) =>
      '${p['date'] ?? p['jour']} ${p['debut']} ${p['fin']}';

  void _ajouter(Iterable<Map<String, dynamic>> plages) {
    final deja = widget.valeur.map(_signe).toSet();
    widget.changer!([
      ...widget.valeur,
      for (final p in plages)
        if (deja.add(_signe(p))) p,
    ]);
  }

  void _valider() {
    if (_fin.compareTo(_debut) <= 0) {
      setState(
          () => _message = t('L\'heure de fin doit suivre l\'heure de début.'));
      return;
    }
    if (_semaine ? _jours.isEmpty : _date == null) {
      setState(() => _message = t('Choisissez un jour.'));
      return;
    }
    final heures = {'debut': _debut, 'fin': _fin};
    _ajouter([
      if (_semaine)
        for (final j in _jours.toList()..sort()) {'jour': j, ...heures}
      else
        {'date': _date, ...heures},
    ]);
    setState(() {
      _message = null;
      _jours.clear();
      _date = null;
    });
  }

  Future<void> _suggerer() async {
    setState(() {
      _cherche = true;
      _message = null;
    });
    try {
      final l = await widget.suggerer!();
      if (mounted) {
        setState(() {
          _libres = l;
          if (l.isEmpty) {
            _message = t('Aucune heure libre trouvée dans votre agenda.');
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _message = messageErreur(e));
    } finally {
      if (mounted) setState(() => _cherche = false);
    }
  }

  Widget _heure(String label, String valeur, ValueChanged<String> poser) =>
      Expanded(
        child: DropdownButtonFormField<String>(
          initialValue: valeur,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            for (final h in _heures)
              DropdownMenuItem(value: h, child: Text(valeurLtr(h))),
          ],
          onChanged: widget.changer == null ? null : (v) => poser(v!),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final deja = widget.valeur.map(_signe).toSet();
    final actif = widget.changer != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.valeur.isEmpty)
        Text(t('Aucun créneau pour le moment.'),
            style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final p in widget.valeur)
          InputChip(
            label: Text(textePlage(p)),
            deleteButtonTooltipMessage: t('Retirer'),
            onDeleted: actif
                ? () => widget.changer!([
                      for (final x in widget.valeur)
                        if (_signe(x) != _signe(p)) x,
                    ])
                : null,
          ),
      ]),
      if (widget.suggerer != null) ...[
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
              onPressed: actif && !_cherche ? _suggerer : null,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(_cherche
                  ? t('Lecture de votre agenda…')
                  : t('Trouver mes heures libres'))),
        ),
        if (_libres case final l? when l.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(t('Touchez celles que vous voulez proposer.'),
              style:
                  TextStyle(fontSize: 12, color: context.textSecondaryColor)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final p in l)
              if (!deja.contains(_signe(p)))
                ActionChip(
                    avatar: const Icon(Icons.add_rounded, size: 18),
                    label: Text(textePlage(p)),
                    onPressed: actif ? () => _ajouter([p]) : null),
          ]),
        ],
      ],
      const Divider(height: 24),
      Wrap(spacing: 8, runSpacing: 4, children: [
        ChoiceChip(
            label: Text(t('Chaque semaine')),
            selected: _semaine,
            onSelected: actif ? (_) => setState(() => _semaine = true) : null),
        ChoiceChip(
            label: Text(t('Une seule date')),
            selected: !_semaine,
            onSelected: actif ? (_) => setState(() => _semaine = false) : null),
      ]),
      const SizedBox(height: 8),
      if (_semaine)
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (var j = 0; j < 7; j++)
            FilterChip(
              label: Text(nomJourCourt(j)),
              tooltip: nomJour(j),
              selected: _jours.contains(j),
              onSelected: actif
                  ? (oui) =>
                      setState(() => oui ? _jours.add(j) : _jours.remove(j))
                  : null,
            ),
        ])
      else
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
              onPressed: actif
                  ? () async {
                      final d = await choisirJour(context, _date);
                      if (d != null && mounted) setState(() => _date = d);
                    }
                  : null,
              icon: const Icon(Icons.calendar_month_rounded, size: 18),
              label: Text(_date == null
                  ? t('Choisir la date')
                  : dateCourte(DateTime.parse(_date!)))),
        ),
      const SizedBox(height: 10),
      Row(children: [
        _heure(t('Début'), _debut, (v) => setState(() => _debut = v)),
        const SizedBox(width: 10),
        _heure(t('Fin'), _fin, (v) => setState(() => _fin = v)),
      ]),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(_message!,
                style: TextStyle(
                    fontSize: 12, color: context.encre(AppColors.danger))),
          ),
        ),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.tonalIcon(
            onPressed: actif ? _valider : null,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(t('Ajouter ce créneau'))),
      ),
    ]);
  }
}

Future<String?> choisirJour(BuildContext context, String? actuel) async {
  final aujourdhui = DateTime.now();
  final d = await showDatePicker(
    context: context,
    initialDate: DateTime.tryParse(actuel ?? '') ?? aujourdhui,
    firstDate: DateTime(aujourdhui.year - 1),
    lastDate: DateTime(aujourdhui.year + 2, 12, 31),
  );
  return d == null ? null : jourIso(d);
}

/// Jours retirés d'une répétition : vacances, déplacement…
class ChoixDates extends StatelessWidget {
  final List<String> valeur;
  final ValueChanged<Object?>? changer;
  const ChoixDates({super.key, required this.valeur, this.changer});

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final d in valeur)
          InputChip(
            label: Text(dateCourte(DateTime.parse(d))),
            deleteButtonTooltipMessage: t('Retirer'),
            onDeleted: changer == null
                ? null
                : () => changer!([
                      for (final x in valeur)
                        if (x != d) x,
                    ]),
          ),
        ActionChip(
          avatar: const Icon(Icons.add_rounded, size: 18),
          label: Text(t('Ajouter une date')),
          onPressed: changer == null
              ? null
              : () async {
                  final d = await choisirJour(context, null);
                  if (d != null) changer!({...valeur, d}.toList()..sort());
                },
        ),
      ]);
}
