import 'package:flutter/material.dart';

import '../../models/etablissement_model.dart';
import '../../models/matiere_model.dart';
import '../../models/promo.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';

abstract final class Valider {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? requis(String? v) =>
      (v ?? '').trim().isEmpty ? t('Champ obligatoire') : null;

  static String? email(String? v) {
    final texte = (v ?? '').trim();
    if (texte.isEmpty) return t('Email requis');
    return _email.hasMatch(texte) ? null : t('Email invalide');
  }

  static String? motDePasse(String? v) =>
      (v ?? '').length < 6 ? t('6 caractères minimum') : null;

  /// Entier compris entre [min] et [max].
  static String? Function(String?) entier(int min, int max) => (v) {
        final n = int.tryParse((v ?? '').trim());
        return n == null || n < min || n > max
            ? t('Entre {min} et {max}', {'min': min, 'max': max})
            : null;
      };

  /// `null` si le texte n'est pas une note entre 0 et 20.
  static double? note(String texte) {
    final n = double.tryParse(texte.trim().replaceAll(',', '.'));
    return n == null || n.isNaN || n < 0 || n > 20 ? null : n;
  }
}

/// Champ de mot de passe avec bouton « afficher ».
class ChampMotDePasse extends StatefulWidget {
  final TextEditingController controller;
  final String? label;
  final String? Function(String?)? validator;
  final Iterable<String> autofill;
  final ValueChanged<String>? onSubmitted;

  const ChampMotDePasse({
    super.key,
    required this.controller,
    this.label,
    this.validator = Valider.motDePasse,
    this.autofill = const [AutofillHints.password],
    this.onSubmitted,
  });

  @override
  State<ChampMotDePasse> createState() => _ChampMotDePasseState();
}

class _ChampMotDePasseState extends State<ChampMotDePasse> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: !_visible,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: widget.autofill,
        validator: widget.validator,
        onFieldSubmitted: widget.onSubmitted,
        textInputAction: widget.onSubmitted == null
            ? TextInputAction.next
            : TextInputAction.done,
        decoration: InputDecoration(
          labelText: widget.label ?? t('Mot de passe'),
          prefixIcon: const Icon(Icons.lock_outlined),
          suffixIcon: IconButton(
            tooltip: _visible ? t('Masquer') : t('Afficher'),
            icon: Icon(_visible
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
      );
}

class ChampEmail extends StatelessWidget {
  final TextEditingController controller;
  const ChampEmail({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        textInputAction: TextInputAction.next,
        validator: Valider.email,
        decoration: InputDecoration(
          labelText: t('Adresse email'),
          prefixIcon: const Icon(Icons.email_outlined),
        ),
      );
}

/// Choix du niveau puis de la filière correspondante, parmi [catalogue].
class ChoixPromo extends StatelessWidget {
  final List<Filiere> catalogue;
  final String niveau;
  final String filiere;
  final void Function(String niveau, String filiere) onChange;

  const ChoixPromo({
    super.key,
    required this.catalogue,
    required this.niveau,
    required this.filiere,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final niveaux = {for (final f in catalogue) ...f.niveaux}.toList()..sort();
    List<Filiere> pour(String n) => [
          for (final f in catalogue)
            if (f.niveaux.contains(n)) f
        ];
    final filieres = pour(niveau);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<String>(
            initialValue: niveau,
            isExpanded: true,
            decoration: InputDecoration(labelText: t('Niveau')),
            items: [
              for (final n in niveaux)
                DropdownMenuItem(value: n, child: Text(n)),
            ],
            onChanged: (v) {
              final choix = pour(v!);
              onChange(
                  v,
                  choix.any((f) => f.code == filiere)
                      ? filiere
                      : choix.first.code);
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<String>(
            // Le champ repart d'un état neuf quand la liste change.
            key: ValueKey(niveau),
            initialValue: filiere,
            isExpanded: true,
            decoration: InputDecoration(labelText: t('Filière')),
            items: [
              for (final f in filieres)
                DropdownMenuItem(
                  value: f.code,
                  child: Text(f.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                ),
            ],
            onChanged: (v) => onChange(niveau, v!),
          ),
        ),
      ],
    );
  }
}

/// Choix d'une promotion parmi toutes celles ouvertes.
class SelecteurPromo extends StatelessWidget {
  final List<Promo> promos;
  final Promo promo;
  final ValueChanged<Promo>? onChange;
  const SelecteurPromo(
      {super.key,
      required this.promos,
      required this.promo,
      required this.onChange});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<Promo>(
        initialValue: promo,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: t('Promotion'),
          prefixIcon: const Icon(Icons.groups_rounded),
        ),
        items: [
          for (final p in promos)
            DropdownMenuItem(value: p, child: Text(p.label)),
        ],
        onChanged: onChange == null ? null : (p) => onChange!(p!),
      );
}

/// Pastilles de choix exclusif.
class ChoixPastilles<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T valeur;
  final ValueChanged<T>? onChange;

  const ChoixPastilles({
    super.key,
    required this.options,
    required this.valeur,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        children: [
          for (final (v, label) in options)
            ChoiceChip(
              label: Text(label),
              selected: v == valeur,
              showCheckmark: false,
              selectedColor: context.accentFond,
              backgroundColor: context.surfaceColor,
              side: BorderSide(
                  color:
                      v == valeur ? context.accentFond : context.borderColor),
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: v == valeur ? Colors.white : context.textSecondaryColor,
              ),
              onSelected: onChange == null ? null : (_) => onChange!(v),
            ),
        ],
      );
}

class SelecteurMatiere extends StatelessWidget {
  final List<MatiereModel> matieres;
  final String? valeur;
  final ValueChanged<String>? onChange;

  const SelecteurMatiere({
    super.key,
    required this.matieres,
    required this.valeur,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: matieres.any((m) => m.id == valeur) ? valeur : null,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: t('Matière'),
          prefixIcon: const Icon(Icons.book_rounded),
        ),
        validator: (v) => v == null ? t('Choisissez une matière') : null,
        items: [
          for (final m in matieres)
            DropdownMenuItem(
              value: m.id,
              child: Text(
                '${m.nom} (${Promo.depuisId(m.promoId)?.label ?? m.promoId})',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChange == null ? null : (v) => onChange!(v!),
      );
}
