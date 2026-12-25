import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/nombres.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/ui.dart';
import '../../models/devoir_model.dart';
import '../../models/fiche.dart';
import '../../models/rendu_model.dart';
import '../plateforme/console_commun.dart' show cleUnique;

/// Questions d'un QCM, puis le résultat. La correction est faite par le
/// serveur : l'application ne connaît les bonnes réponses qu'après l'envoi.
class FeuilleQcm extends ConsumerStatefulWidget {
  final DevoirModel devoir;
  final RenduModel? rendu;
  const FeuilleQcm({super.key, required this.devoir, required this.rendu});

  @override
  ConsumerState<FeuilleQcm> createState() => _FeuilleQcmState();
}

class _FeuilleQcmState extends ConsumerState<FeuilleQcm> with SoumissionMixin {
  final _reponses = <int, int>{};

  /// Bonnes réponses, connues une fois la copie enregistrée.
  List<int>? _bonnes;

  @override
  void initState() {
    super.initState();
    if (widget.rendu != null) _relire();
  }

  /// Une copie déjà rendue n'est pas notée une seconde fois : le même appel
  /// renvoie seulement le corrigé.
  Future<void> _relire() async {
    try {
      final r = Fiche.reponse(await appelerServeur(context, ref, 'qcm.repondre',
          {'devoirId': widget.devoir.id, 'reponses': const <int>[]}));
      if (mounted) setState(() => _bonnes = _entiers(r));
    } catch (_) {
      // Hors connexion, la note reste affichée, sans le corrigé.
    }
  }

  static List<int> _entiers(Fiche r) => [
        for (final b in r.champ('bonnes') is List
            ? r.champ('bonnes')! as List
            : const [])
          (b as num).toInt(),
      ];

  Future<void> _envoyer() async {
    final manquantes = widget.devoir.questions.length - _reponses.length;
    if (!await confirmer(
      context,
      titre: t('Envoyer vos réponses ?'),
      message: [
        if (manquantes > 0)
          tn(manquantes, '{n} question sans réponse.',
              '{n} questions sans réponse.'),
        t('Une seule tentative : les réponses ne changeront plus.'),
      ].join('\n'),
      action: t('Envoyer'),
    )) {
      return;
    }
    await soumettre(() async {
      final r =
          Fiche.reponse(await appelerServeur(context, ref, 'qcm.repondre', {
        'devoirId': widget.devoir.id,
        'reponses': [
          for (var i = 0; i < widget.devoir.questions.length; i++)
            _reponses[i] ?? -1,
        ],
      }));
      if (mounted) setState(() => _bonnes = _entiers(r));
    }, succes: t('Réponses enregistrées'), enLigne: true);
  }

  @override
  Widget build(BuildContext context) {
    final rendu = widget.rendu;
    final fini = rendu != null || _bonnes != null;
    final donnees = rendu?.reponses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rendu?.note case final note?) ...[
          BandeauInfo(t('Résultat : {note}/20', {'note': nombre(note)}),
              icone: Icons.check_circle_rounded, couleur: AppColors.success),
          const SizedBox(height: 14),
        ],
        if (fini && (_bonnes?.isEmpty ?? false)) ...[
          BandeauInfo(t('Le corrigé sera visible après l\'échéance.')),
          const SizedBox(height: 14),
        ],
        for (final (i, q) in widget.devoir.questions.indexed) ...[
          Carte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TexteLibre('${i + 1}. ${q.enonce}',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor)),
                const SizedBox(height: 6),
                RadioGroup<int>(
                  groupValue: donnees != null && i < donnees.length
                      ? donnees[i]
                      : _reponses[i],
                  onChanged: (v) {
                    if (!fini && !envoi && v != null) {
                      setState(() => _reponses[i] = v);
                    }
                  },
                  child: Column(children: [
                    for (final (n, c) in q.choix.indexed)
                      RadioListTile<int>(
                        value: n,
                        enabled: !fini && !envoi,
                        contentPadding: EdgeInsets.zero,
                        title: TexteLibre(c,
                            style: TextStyle(
                                fontSize: 14, color: context.textPrimaryColor)),
                        subtitle: _bonnes != null &&
                                i < _bonnes!.length &&
                                _bonnes![i] == n
                            ? Text(t('Bonne réponse'),
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: context.encre(AppColors.success)))
                            : null,
                      ),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (!fini)
          GradientButton(
              label: t('Envoyer mes réponses'),
              chargement: envoi,
              onPressed: _envoyer),
      ],
    );
  }
}

class _Question {
  final enonce = TextEditingController();
  final choix = [TextEditingController(), TextEditingController()];
  int bonne = 0;

  void fermer() {
    enonce.dispose();
    for (final c in choix) {
      c.dispose();
    }
  }
}

/// Création d'un QCM pour une classe.
class CreerQcmScreen extends ConsumerStatefulWidget {
  final String classeId;
  const CreerQcmScreen({super.key, required this.classeId});

  @override
  ConsumerState<CreerQcmScreen> createState() => _CreerQcmScreenState();
}

class _CreerQcmScreenState extends ConsumerState<CreerQcmScreen>
    with SoumissionMixin {
  final _formulaire = GlobalKey<FormState>();
  final _titre = TextEditingController();
  final _consigne = TextEditingController();
  final _chapitre = TextEditingController();
  final _questions = [_Question()];

  /// Un second appui après une coupure ne crée pas un second QCM.
  final _cle = cleUnique();
  DateTime? _echeance;
  String _type = 'td';
  bool _modifie = false;

  String get _accueil => '${AppRoutes.classesEnseignant}/${widget.classeId}';

  @override
  void dispose() {
    _titre.dispose();
    _consigne.dispose();
    _chapitre.dispose();
    for (final q in _questions) {
      q.fermer();
    }
    super.dispose();
  }

  Future<void> _choisirEcheance() async {
    final maintenant = ref.read(horlogeProvider)();
    final jour = await showDatePicker(
        context: context,
        initialDate: _echeance ?? maintenant.add(const Duration(days: 7)),
        firstDate: maintenant,
        lastDate: maintenant.add(const Duration(days: 366)));
    if (jour == null || !mounted) return;
    final heure = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 23, minute: 59));
    if (heure == null || !mounted) return;
    setState(() {
      _modifie = true;
      _echeance = tz.TZDateTime(ref.read(calendrierProvider).lieu, jour.year,
          jour.month, jour.day, heure.hour, heure.minute);
    });
  }

  Future<void> _publier() async {
    if (!_formulaire.currentState!.validate()) return;
    if (_echeance == null) {
      afficherMessage(context, t('Choisissez une échéance.'), erreur: true);
      return;
    }
    final ok = await soumettre(
      () => appelerServeur(context, ref, 'qcm.creer', {
        'classeId': widget.classeId,
        'cle': _cle,
        'titre': _titre.text.trim(),
        'consigne': _consigne.text.trim(),
        'chapitre': _chapitre.text.trim(),
        'typeNote': _type,
        'deadline': _echeance!.toUtc().toIso8601String(),
        'questions': [
          for (final q in _questions)
            {
              'enonce': q.enonce.text.trim(),
              'choix': [for (final c in q.choix) c.text.trim()],
              'bonne': q.bonne,
            },
        ],
      }),
      succes: t('QCM publié'),
      enLigne: true,
    );
    if (!ok || !mounted) return;
    setState(() => _modifie = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.retour(_accueil);
    });
  }

  @override
  Widget build(BuildContext context) => GardeSaisie(
        modifie: _modifie,
        child: PageListe(
          titre: t('Créer un QCM'),
          accueil: _accueil,
          body: Form(
            key: _formulaire,
            onChanged: () {
              if (!_modifie) setState(() => _modifie = true);
            },
            child: ListView(
              padding: margesPage(context, sousBarre: true),
              children: [
                _champ(_titre, t('Titre'), max: 300),
                _champ(_consigne, t('Consigne (facultatif)'),
                    max: 5000, requis: false),
                _champ(_chapitre, t('Chapitre (facultatif)'),
                    max: 120, requis: false),
                Carte(
                  onTap: envoi ? null : _choisirEcheance,
                  child: Row(children: [
                    Icon(Icons.event_rounded, color: context.accent),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            _echeance == null
                                ? t('Choisir l\'échéance')
                                : t('Échéance : {deadline}',
                                    {'deadline': dateHeure(_echeance!)}),
                            style: TextStyle(color: context.textPrimaryColor))),
                  ]),
                ),
                const SizedBox(height: 14),
                ChoixPastilles<String>(
                  options: [
                    ('td', t('TD')),
                    ('tp', t('TP')),
                    ('examen', t('Examen')),
                  ],
                  valeur: _type,
                  onChange: (v) => setState(() => _type = v),
                ),
                const SizedBox(height: 20),
                for (final (i, q) in _questions.indexed) _question(i, q),
                OutlinedButton.icon(
                  onPressed: envoi || _questions.length >= 50
                      ? null
                      : () => setState(() => _questions.add(_Question())),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(t('Ajouter une question')),
                ),
                const SizedBox(height: 20),
                GradientButton(
                    label: t('Publier le QCM'),
                    chargement: envoi,
                    onPressed: _publier),
              ],
            ),
          ),
        ),
      );

  Widget _champ(TextEditingController c, String label,
          {required int max, bool requis = true, Widget? suffixe}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c,
          enabled: !envoi,
          maxLength: max,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
              labelText: label, counterText: '', suffixIcon: suffixe),
          validator: (v) =>
              requis && (v ?? '').trim().isEmpty ? t('Champ requis') : null,
        ),
      );

  Widget _question(int i, _Question q) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Carte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TitreSection(t('Question {n}', {'n': i + 1}),
                  action: _questions.length == 1
                      ? null
                      : IconButton(
                          tooltip: t('Retirer cette question'),
                          onPressed: envoi
                              ? null
                              : () {
                                  setState(() => _questions.removeAt(i));
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) => q.fermer());
                                },
                          icon: const Icon(Icons.delete_outline_rounded))),
              const SizedBox(height: 10),
              _champ(q.enonce, t('Énoncé'), max: 1000),
              Text(t('Cochez la bonne réponse.'),
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
              const SizedBox(height: 8),
              RadioGroup<int>(
                groupValue: q.bonne,
                onChanged: (v) => setState(() => q.bonne = v ?? 0),
                child: Column(children: [
                  for (final (n, c) in q.choix.indexed)
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            label: t('Bonne réponse : proposition {n}',
                                {'n': n + 1}),
                            child: Radio<int>(value: n, enabled: !envoi),
                          ),
                          Expanded(
                            child: _champ(c, t('Proposition {n}', {'n': n + 1}),
                                max: 200,
                                suffixe: q.choix.length <= 2
                                    ? null
                                    : IconButton(
                                        tooltip: t('Retirer'),
                                        onPressed: () {
                                          setState(() {
                                            q.choix.removeAt(n);
                                            if (q.bonne >= q.choix.length ||
                                                q.bonne == n) {
                                              q.bonne = 0;
                                            } else if (q.bonne > n) {
                                              q.bonne--;
                                            }
                                          });
                                          WidgetsBinding.instance
                                              .addPostFrameCallback(
                                                  (_) => c.dispose());
                                        },
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18))),
                          ),
                        ]),
                ]),
              ),
              if (q.choix.length < 6)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                      onPressed: envoi
                          ? null
                          : () => setState(
                              () => q.choix.add(TextEditingController())),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(t('Ajouter une proposition'))),
                ),
            ],
          ),
        ),
      );
}
