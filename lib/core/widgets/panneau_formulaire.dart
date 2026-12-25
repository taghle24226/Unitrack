import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/auth_service.dart';
import '../../services/unitrack_repository.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../utils/dates.dart';
import '../utils/montants.dart';
import 'fichiers.dart';
import 'formulaire.dart';
import 'identite.dart';
import 'ui.dart';
import 'verre.dart';

/// Valeurs saisies, par clé de champ.
typedef Valeurs = Map<String, Object?>;

typedef Verification = Future<Map<String, Object?>?> Function(
    BuildContext, Map<String, Object?>);

/// Champ d'un formulaire de panneau. [initiale] préremplit la saisie.
sealed class Champ {
  final String cle, label;
  final String? aide;
  final bool requis;
  final Object? initiale;
  const Champ(this.cle, this.label,
      {this.aide, this.requis = true, this.initiale});
}

class ChampTexte extends Champ {
  final int lignes, max;
  final bool email, code;
  const ChampTexte(super.cle, super.label,
      {super.aide,
      super.requis,
      String super.initiale = '',
      this.lignes = 1,
      this.max = 200,
      this.email = false,
      this.code = false});
}

class ChampNombre extends Champ {
  final int min, max;
  const ChampNombre(super.cle, super.label,
      {super.aide,
      super.requis,
      int? super.initiale,
      this.min = 0,
      this.max = 1000000});
}

/// Montant saisi dans la devise, transmis en plus petite unité.
class ChampMontant extends Champ {
  final String devise;
  const ChampMontant(super.cle, super.label,
      {super.aide, super.requis, int? super.initiale, required this.devise});
}

class ChampChoix extends Champ {
  final List<(String, String)> options;
  const ChampChoix(super.cle, super.label,
      {super.aide,
      super.requis,
      String? super.initiale,
      required this.options});
}

class ChampPlusieurs extends Champ {
  final List<(String, String)> options;
  const ChampPlusieurs(super.cle, super.label,
      {super.aide,
      super.requis,
      Iterable<String> super.initiale = const [],
      required this.options});
}

class ChampOui extends Champ {
  const ChampOui(super.cle, super.label,
      {super.aide, bool super.initiale = false})
      : super(requis: false);
}

/// Jour, transmis « 2026-10-05 ».
class ChampDate extends Champ {
  const ChampDate(super.cle, super.label,
      {super.aide, super.requis, String? super.initiale});
}

/// Champ dessiné par l'appelant : horaires, disciplines, dates exclues…
/// [verifier] renvoie le message à afficher, ou `null` si la valeur convient.
class ChampLibre extends Champ {
  final Widget Function(Object? valeur, ValueChanged<Object?>? changer)
      dessiner;
  final String? Function(Object?)? verifier;
  const ChampLibre(super.cle, super.label,
      {super.aide,
      super.requis,
      super.initiale,
      required this.dessiner,
      this.verifier});
}

/// Fichier, transmis en base 64 : `{nom, base64}`.
class ChampFichier extends Champ {
  const ChampFichier(super.cle, super.label, {super.aide, super.requis});
}

/// Panneau de saisie relié au serveur. Reste ouvert tant que l'opération n'a
/// pas réussi, avec l'erreur sous les champs. Renvoie la réponse du serveur, ou
/// `null` si la personne abandonne.
///
/// [enregistrer] remplace l'appel au serveur quand les règles permettent
/// d'écrire directement : la saisie part alors même hors connexion.
///
/// [verifier] interroge le serveur avant l'envoi : il renvoie les valeurs à
/// ajouter, ou `null` si la personne préfère corriger sa saisie.
///
/// [champs] est rappelé à chaque saisie : un champ peut dépendre d'un autre.
Future<Map<String, dynamic>?> ouvrirFormulaire(
  BuildContext context, {
  required String titre,
  required List<Champ> Function(Valeurs) champs,
  required String bouton,
  String action = '',
  Map<String, Object?> Function(Valeurs)? donnees,
  Future<void> Function(Valeurs)? enregistrer,
  Verification? verifier,
  String? message,
  Widget Function(BuildContext, Valeurs)? apercu,
  String? succes,
  bool danger = false,
}) async {
  final reponse = await ouvrirPanneau<Map<String, dynamic>>(
    context,
    (_) => _Formulaire(
      titre: titre,
      message: message,
      champs: champs,
      bouton: bouton,
      action: action,
      donnees: donnees ?? (v) => v,
      enregistrer: enregistrer,
      verifier: verifier,
      apercu: apercu,
      danger: danger,
    ),
  );
  if (reponse != null && succes != null && context.mounted) {
    afficherMessage(context, succes);
  }
  return reponse;
}

class _Formulaire extends ConsumerStatefulWidget {
  final String titre, bouton, action;
  final String? message;
  final List<Champ> Function(Valeurs) champs;
  final Map<String, Object?> Function(Valeurs) donnees;
  final Future<void> Function(Valeurs)? enregistrer;
  final Verification? verifier;
  final Widget Function(BuildContext, Valeurs)? apercu;
  final bool danger;
  const _Formulaire({
    required this.titre,
    required this.message,
    required this.champs,
    required this.bouton,
    required this.action,
    required this.donnees,
    required this.enregistrer,
    required this.verifier,
    required this.apercu,
    required this.danger,
  });

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> {
  final _cle = GlobalKey<FormState>();
  final _controleurs = <String, TextEditingController>{};
  final Valeurs _valeurs = {};
  bool _envoi = false;
  String? _erreur;

  /// Établissement ouvert avec le panneau : en changer entre-temps n'y envoie
  /// pas la saisie.
  late final String _etablissement = ref.read(institutionIdProvider);

  @override
  void initState() {
    super.initState();
    _etablissement;
  }

  @override
  void dispose() {
    for (final c in _controleurs.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Installe les champs apparus depuis le dernier affichage.
  List<Champ> _preparer() {
    for (final c in widget.champs(_valeurs)) {
      if (_valeurs.containsKey(c.cle)) continue;
      _valeurs[c.cle] = switch (c) {
        ChampPlusieurs() => {...(c.initiale as Iterable<String>)},
        ChampChoix() => c.initiale ??
            (c.requis && c.options.length == 1 ? c.options.first.$1 : null),
        ChampTexte() => c.initiale,
        _ => c.initiale,
      };
    }
    return widget.champs(_valeurs);
  }

  void _poser(String cle, Object? v) => setState(() => _valeurs[cle] = v);

  TextEditingController _controleur(Champ c, String texte) =>
      _controleurs.putIfAbsent(c.cle, () => TextEditingController(text: texte));

  Future<void> _envoyer() async {
    if (_envoi || !_cle.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      if (ref.read(institutionIdProvider) != _etablissement) {
        throw AuthErreur(t('L\'établissement ouvert a changé. Recommencez.'));
      }
      final plus = widget.verifier == null
          ? const <String, Object?>{}
          : await widget.verifier!(context, widget.donnees(_valeurs));
      if (plus == null || !mounted) return;
      final Map<String, dynamic> reponse;
      if (widget.enregistrer case final local?) {
        await ecrire(local(_valeurs));
        reponse = const {};
      } else {
        reponse = await appelerServeur(context, ref, widget.action,
            {...widget.donnees(_valeurs), ...plus});
      }
      if (mounted) Navigator.pop(context, reponse);
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final champs = _preparer();
    return SingleChildScrollView(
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
            Semantics(
              header: true,
              child: Text(widget.titre,
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor)),
            ),
            if (widget.message != null) ...[
              const SizedBox(height: 6),
              Text(widget.message!,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: context.textSecondaryColor)),
            ],
            const SizedBox(height: 16),
            for (final c in champs) ...[
              KeyedSubtree(key: ValueKey(c.cle), child: _champ(c)),
              const SizedBox(height: 14),
            ],
            if (widget.apercu != null) ...[
              widget.apercu!(context, _valeurs),
              const SizedBox(height: 14),
            ],
            if (_erreur != null) ...[
              BandeauErreur(_erreur!),
              const SizedBox(height: 14),
            ],
            GradientButton(
                label: widget.bouton,
                chargement: _envoi,
                gradient: widget.danger
                    ? const LinearGradient(
                        colors: [AppColors.dangerFonce, AppColors.dangerFonce])
                    : null,
                onPressed: _envoyer),
          ],
        ),
      ),
    );
  }

  InputDecoration _deco(Champ c, {Widget? suffixe}) => InputDecoration(
        labelText: c.requis
            ? c.label
            : t('{champ} (facultatif)', {
                'champ': c.label,
              }),
        helperText: c.aide,
        helperMaxLines: 4,
        errorMaxLines: 3,
        suffixIcon: suffixe,
        counterText: '',
      );

  Widget _champ(Champ c) => switch (c) {
        ChampTexte() => TextFormField(
            controller: _controleur(c, c.initiale! as String),
            maxLength: c.max,
            maxLines: c.lignes == 1 ? 1 : null,
            minLines: c.lignes,
            enabled: !_envoi,
            textDirection: c.email || c.code ? TextDirection.ltr : null,
            autocorrect: !c.email && !c.code,
            textCapitalization: c.code
                ? TextCapitalization.characters
                : c.email
                    ? TextCapitalization.none
                    : TextCapitalization.sentences,
            keyboardType: c.email
                ? TextInputType.emailAddress
                : c.lignes > 1
                    ? TextInputType.multiline
                    : null,
            decoration: _deco(c),
            validator: (v) => !c.requis && (v ?? '').trim().isEmpty
                ? null
                : c.email
                    ? Valider.email(v)
                    : Valider.requis(v),
            onChanged: (v) => _poser(c.cle, v),
          ),
        ChampNombre() => TextFormField(
            controller: _controleur(c, '${c.initiale ?? ''}'),
            enabled: !_envoi,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: _deco(c),
            validator: (v) => !c.requis && (v ?? '').trim().isEmpty
                ? null
                : Valider.entier(c.min, c.max)(v),
            onChanged: (v) => _poser(c.cle, int.tryParse(v)),
          ),
        ChampMontant() => TextFormField(
            controller: _controleur(
                c,
                c.initiale == null
                    ? ''
                    : montantSaisie(c.initiale! as int, c.devise)),
            enabled: !_envoi,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            decoration: _deco(c).copyWith(suffixText: c.devise),
            validator: (v) => !c.requis && (v ?? '').trim().isEmpty
                ? null
                : lireMontant(v ?? '', c.devise) == null
                    ? t('Montant incorrect')
                    : null,
            onChanged: (v) => _poser(c.cle, lireMontant(v, c.devise)),
          ),
        ChampChoix() => DropdownButtonFormField<String>(
            initialValue: c.options.any((o) => o.$1 == _valeurs[c.cle])
                ? _valeurs[c.cle] as String?
                : null,
            isExpanded: true,
            decoration: _deco(c),
            validator: (v) =>
                c.requis && v == null ? t('Champ obligatoire') : null,
            items: [
              if (!c.requis)
                const DropdownMenuItem(value: '', child: Text('—')),
              for (final (v, label) in c.options)
                DropdownMenuItem(
                    value: v,
                    child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _envoi ? null : (v) => _poser(c.cle, v),
          ),
        ChampPlusieurs() => FormField<Set<String>>(
            validator: (_) =>
                c.requis && (_valeurs[c.cle]! as Set<String>).isEmpty
                    ? t('Choisissez au moins une valeur')
                    : null,
            builder: (etat) => InputDecorator(
              decoration: _deco(c).copyWith(errorText: etat.errorText),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (v, label) in c.options)
                    FilterChip(
                      label: Text(label),
                      selected: (_valeurs[c.cle]! as Set<String>).contains(v),
                      onSelected: _envoi
                          ? null
                          : (oui) {
                              final s = {...(_valeurs[c.cle]! as Set<String>)};
                              oui ? s.add(v) : s.remove(v);
                              _poser(c.cle, s);
                            },
                    ),
                ],
              ),
            ),
          ),
        ChampOui() => SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(c.label, style: const TextStyle(fontSize: 14)),
            subtitle: c.aide == null
                ? null
                : Text(c.aide!, style: const TextStyle(fontSize: 12)),
            value: _valeurs[c.cle] == true,
            onChanged: _envoi ? null : (v) => _poser(c.cle, v),
          ),
        ChampDate() => FormField<String>(
            validator: (_) => c.requis && _valeurs[c.cle] == null
                ? t('Champ obligatoire')
                : null,
            builder: (etat) => InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _envoi ? null : () => _choisirDate(c),
              child: InputDecorator(
                isEmpty: _valeurs[c.cle] == null,
                decoration:
                    _deco(c, suffixe: const Icon(Icons.calendar_month_rounded))
                        .copyWith(errorText: etat.errorText),
                child: _valeurs[c.cle] == null
                    ? null
                    : Text(
                        dateCourte(DateTime.parse(_valeurs[c.cle]! as String))),
              ),
            ),
          ),
        ChampLibre() => FormField<Object?>(
            validator: (_) => c.verifier?.call(_valeurs[c.cle]),
            builder: (etat) => InputDecorator(
              decoration: _deco(c).copyWith(errorText: etat.errorText),
              child: c.dessiner(
                  _valeurs[c.cle], _envoi ? null : (v) => _poser(c.cle, v)),
            ),
          ),
        ChampFichier() => FormField<FichierChoisi>(
            validator: (_) => c.requis && _valeurs[c.cle] == null
                ? t('Fichier obligatoire')
                : null,
            builder: (etat) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    c.requis
                        ? c.label
                        : t('{champ} (facultatif)', {'champ': c.label}),
                    style: TextStyle(
                        fontSize: 13, color: context.textSecondaryColor)),
                const SizedBox(height: 6),
                SelecteurFichier(
                    fichier: _valeurs[c.cle] as FichierChoisi?,
                    actif: !_envoi,
                    onChange: (f) => _poser(c.cle, f)),
                if (c.aide != null || etat.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(etat.errorText ?? c.aide!,
                        style: TextStyle(
                            fontSize: 12,
                            color: etat.hasError
                                ? context.encre(AppColors.danger)
                                : context.textSecondaryColor)),
                  ),
              ],
            ),
          ),
      };

  Future<void> _choisirDate(ChampDate c) async {
    final actuelle = DateTime.tryParse('${_valeurs[c.cle] ?? ''}');
    final d = await showDatePicker(
      context: context,
      initialDate: actuelle ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null && mounted) _poser(c.cle, jourIso(d));
  }
}

/// Fichier choisi, prêt à être envoyé au serveur.
Map<String, Object?>? fichierTransmis(Object? v) => v is FichierChoisi
    ? {'nom': v.nom, 'base64': base64Encode(v.octets)}
    : null;

/// « 2026-10-05 »
String jourIso(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
