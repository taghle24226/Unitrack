import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import 'ui.dart';

/// Filtres d'une liste, retenus sur l'appareil et par établissement : ceux de
/// l'un ne s'appliquent jamais à l'autre. Le texte cherché, lui, n'est pas
/// enregistré : il peut contenir le nom d'une personne.
class FiltresNotifier extends FamilyNotifier<Map<String, String>, String> {
  String get _cle => 'filtres/$arg';

  @override
  Map<String, String> build(String arg) {
    SharedPreferences.getInstance().then((p) {
      final l = p.getStringList(_cle);
      if (l == null) return;
      state = {
        for (final f in l)
          if (f.split('=') case [final c, final v]) c: v,
      };
    }).ignore();
    return const {};
  }

  Future<void> definir(String filtre, String valeur) async {
    state = {...state, filtre: valeur}..removeWhere((_, v) => v.isEmpty);
    await (await SharedPreferences.getInstance()).setStringList(
        _cle, [for (final e in state.entries) '${e.key}=${e.value}']);
  }
}

final filtresProvider =
    NotifierProvider.family<FiltresNotifier, Map<String, String>, String>(
        FiltresNotifier.new);

class Filtre<T> {
  final String cle, label;
  final List<(String, String)> options;
  final bool Function(T, String) garde;
  const Filtre(this.cle, this.label, this.options, this.garde);
}

/// Liste avec recherche, filtres et pages. À placer dans une [PageListe].
class ListeDonnees<T> extends ConsumerStatefulWidget {
  /// Identifie l'écran, pour retrouver ses filtres.
  final String cle;
  final List<T> elements;

  /// Texte dans lequel on cherche.
  final String Function(T) texte;
  final List<Filtre<T>> filtres;
  final Widget Function(BuildContext, T) ligne;

  /// Au-dessus de la recherche.
  final List<Widget> entete;
  final Widget vide;
  final int parPage;
  final bool sousBarre;
  final double colonne;

  /// Lit la suite sur le serveur, `null` si tout est déjà là.
  final VoidCallback? suite;

  const ListeDonnees({
    super.key,
    required this.cle,
    required this.elements,
    required this.texte,
    required this.ligne,
    required this.vide,
    this.filtres = const [],
    this.entete = const [],
    this.parPage = 25,
    this.sousBarre = true,
    this.colonne = 760,
    this.suite,
  });

  @override
  ConsumerState<ListeDonnees<T>> createState() => _ListeDonneesState<T>();
}

class _ListeDonneesState<T> extends ConsumerState<ListeDonnees<T>> {
  final _defilement = ScrollController();
  String _texte = '';
  int _page = 0;

  String get _cle => '${ref.read(institutionIdProvider)}/${widget.cle}';

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  void _aller(int page) {
    setState(() => _page = page);
    if (_defilement.hasClients) _defilement.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final choix = ref.watch(filtresProvider(_cle));
    // Un filtre retenu dont l'option n'existe plus est ignoré.
    final actifs = [
      for (final f in widget.filtres)
        if (f.options.any((o) => o.$1 == choix[f.cle])) (f, choix[f.cle]!),
    ];
    final mots = _texte.toLowerCase().split(' ').where((m) => m.isNotEmpty);
    final liste = [
      for (final e in widget.elements)
        if (actifs.every((a) => a.$1.garde(e, a.$2)) &&
            mots.every(widget.texte(e).toLowerCase().contains))
          e,
    ];
    final pages = (liste.length / widget.parPage).ceil().clamp(1, 1 << 20);
    final page = _page.clamp(0, pages - 1);
    final visibles =
        liste.skip(page * widget.parPage).take(widget.parPage).toList();
    final marges = margesPage(context,
        sousBarre: widget.sousBarre, colonne: widget.colonne);
    return CustomScrollView(
      controller: _defilement,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: marges.copyWith(bottom: 12),
          sliver: SliverList.list(children: [
            ...widget.entete,
            if (widget.elements.isNotEmpty) ...[
              TextField(
                onChanged: (v) => setState(() {
                  _texte = v;
                  _page = 0;
                }),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: t('Rechercher'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              if (widget.filtres.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in widget.filtres)
                    BoutonFiltre(
                      label: f.label,
                      options: f.options,
                      valeur: actifs
                          .where((a) => a.$1 == f)
                          .map((a) => a.$2)
                          .firstOrNull,
                      onChange: (v) {
                        setState(() => _page = 0);
                        ref
                            .read(filtresProvider(_cle).notifier)
                            .definir(f.cle, v);
                      },
                    ),
                ]),
              ],
              const SizedBox(height: 10),
              Text(tn(liste.length, '{n} élément', '{n} éléments'),
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
            ],
          ]),
        ),
        if (visibles.isEmpty)
          SliverToBoxAdapter(
            child: widget.elements.isEmpty
                ? widget.vide
                : EtatVide(
                    icone: Icons.search_off_rounded,
                    titre: t('Aucun résultat'),
                    message: t('Modifiez la recherche ou retirez un filtre.')),
          ),
        SliverPadding(
          padding: marges.copyWith(top: 0, bottom: pages > 1 ? 8 : null),
          sliver: SliverList.separated(
            itemCount: visibles.length,
            itemBuilder: (context, i) => widget.ligne(context, visibles[i]),
            separatorBuilder: (_, __) => const SizedBox(height: 8),
          ),
        ),
        if (pages > 1)
          SliverPadding(
            padding: marges.copyWith(top: 0),
            sliver: SliverToBoxAdapter(
              child: BarrePages(
                page: page,
                pages: pages,
                precedente: page == 0 ? null : () => _aller(page - 1),
                suivante: page + 1 == pages ? null : () => _aller(page + 1),
              ),
            ),
          ),
        if (widget.suite != null && page + 1 == pages)
          SliverPadding(
            padding: marges.copyWith(top: 0),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: OutlinedButton.icon(
                    onPressed: widget.suite,
                    icon: const Icon(Icons.expand_more_rounded),
                    label: Text(t('Charger les suivants'))),
              ),
            ),
          ),
      ],
    );
  }
}

/// « Page 2 sur 41 », avec les deux flèches. [pages] nul : total inconnu, par
/// exemple hors connexion.
class BarrePages extends StatelessWidget {
  final int page;
  final int? pages;
  final VoidCallback? precedente, suivante;
  const BarrePages(
      {super.key,
      required this.page,
      required this.pages,
      required this.precedente,
      required this.suivante});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: t('Page précédente'),
            onPressed: precedente,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(pages == null
              ? t('Page {n}', {'n': page + 1})
              : t('Page {n} sur {total}', {'n': page + 1, 'total': pages})),
          IconButton(
            tooltip: t('Page suivante'),
            onPressed: suivante,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      );
}

class BoutonFiltre extends StatelessWidget {
  final String label;
  final List<(String, String)> options;
  final String? valeur;
  final ValueChanged<String> onChange;
  const BoutonFiltre(
      {super.key,
      required this.label,
      required this.options,
      required this.valeur,
      required this.onChange});

  @override
  Widget build(BuildContext context) {
    final choisi = options.where((o) => o.$1 == valeur).firstOrNull;
    final actif = choisi != null;
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: onChange,
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: Text(t('Tous'))),
        for (final (v, l) in options)
          CheckedPopupMenuItem(value: v, checked: v == valeur, child: Text(l)),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: actif
              ? context.accent.withAlpha(context.isDark ? 46 : 26)
              : context.surfaceColor,
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: actif ? context.accent : context.borderColor),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(actif ? '$label : ${choisi.$2}' : label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color:
                        actif ? context.accent : context.textSecondaryColor)),
          ),
          const SizedBox(width: 4),
          Icon(Icons.expand_more_rounded,
              size: 18,
              color: actif ? context.accent : context.textSecondaryColor),
        ]),
      ),
    );
  }
}

/// Ligne d'une liste : un titre, un détail, des étiquettes et une valeur.
class LigneDonnee extends StatelessWidget {
  final IconData? icone;
  final Widget? avatar;
  final String titre;
  final String? detail, valeur;
  final List<Widget> etiquettes;
  final Widget? action;
  final VoidCallback? onTap;

  const LigneDonnee({
    super.key,
    required this.titre,
    this.icone,
    this.avatar,
    this.detail,
    this.valeur,
    this.etiquettes = const [],
    this.action,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        rayon: 16,
        onTap: onTap,
        child: LayoutBuilder(builder: (context, c) {
          final large = c.maxWidth >= 480;
          final badges = Wrap(spacing: 6, runSpacing: 4, children: etiquettes);
          return Row(children: [
            if (avatar != null) ...[
              avatar!,
              const SizedBox(width: 12),
            ] else if (icone != null) ...[
              Icon(icone, size: 22, color: context.accent),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimaryColor)),
                  if (detail != null && detail!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(detail!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: context.textSecondaryColor)),
                    ),
                  if (!large && etiquettes.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 6), child: badges),
                ],
              ),
            ),
            if (large && etiquettes.isNotEmpty) ...[
              const SizedBox(width: 12),
              badges,
            ],
            if (valeur != null) ...[
              const SizedBox(width: 12),
              Text(valeur!,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: context.textPrimaryColor)),
            ],
            if (action != null) ...[const SizedBox(width: 8), action!],
            if (onTap != null && action == null) ...[
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded,
                  size: 20, color: context.textHintColor),
            ],
          ]);
        }),
      );
}

/// Carte d'informations : une ligne par valeur renseignée.
class CarteInfos extends StatelessWidget {
  final String? titre;
  final List<(String, String)> lignes;
  final List<Widget> actions;
  const CarteInfos(
      {super.key, this.titre, required this.lignes, this.actions = const []});

  @override
  Widget build(BuildContext context) => Carte(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (titre != null) ...[
              TitreSection(titre!),
              const SizedBox(height: 10),
            ],
            // Une référence ou un numéro se copie.
            SelectionArea(
              child: Column(children: [
                for (final (label, valeur) in lignes)
                  if (valeur.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(label,
                                style: TextStyle(
                                    fontSize: 13,
                                    color: context.textSecondaryColor)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Text(valeur,
                                style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                    color: context.textPrimaryColor)),
                          ),
                        ],
                      ),
                    ),
              ]),
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ],
        ),
      );
}
