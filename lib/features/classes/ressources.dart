import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/widgets/fichiers.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../models/cours_model.dart';
import '../../services/recherche/index_lexical.dart';
import '../recherche/passage_widgets.dart';
import '../recherche/recherche_screen.dart' show EtatIndexation;
import 'classe_screen.dart';
import 'travaux.dart';

/// Documents de la classe : recherche dans leur texte, favoris et révision.
class RessourcesClasse extends ConsumerStatefulWidget {
  final ContexteClasse c;
  const RessourcesClasse(this.c, {super.key});

  @override
  ConsumerState<RessourcesClasse> createState() => _RessourcesClasseState();
}

class _RessourcesClasseState extends ConsumerState<RessourcesClasse> {
  Timer? _attente;
  String _question = '';
  bool _favoris = false;

  @override
  void dispose() {
    _attente?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final assistant =
        ref.watch(experimentalProvider.select((e) => e.assistant));
    return VueAsync(
      valeur: ref.watch(coursClasseProvider(c.id)),
      reessayer: () => ref.invalidate(coursClasseProvider(c.id)),
      contenu: (cours) => ListView(
        padding: margesPage(context, haut: 12),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) {
              _attente?.cancel();
              _attente = Timer(const Duration(milliseconds: 250),
                  () => setState(() => _question = v.trim()));
            },
            decoration: InputDecoration(
              labelText: t('Chercher dans les documents de la classe'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          if (_question.isNotEmpty)
            ..._resultats(cours)
          else ...[
            if (c.etudiant) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoixPastilles<bool>(
                    options: [(false, t('Tous')), (true, t('Favoris'))],
                    valeur: _favoris,
                    onChange: (v) => setState(() => _favoris = v),
                  ),
                  if (assistant && cours.isNotEmpty)
                    FilledButton.tonalIcon(
                        onPressed: () => context
                            .ouvrir('${AppRoutes.assistant}?classe=${c.id}'),
                        icon: const Icon(Icons.auto_stories_rounded, size: 18),
                        label: Text(t('Fiches et assistant'))),
                ],
              ),
              const SizedBox(height: 14),
            ],
            ..._documents(cours),
          ],
        ],
      ),
    );
  }

  List<Widget> _documents(List<CoursModel> cours) {
    final favoris = ref.watch(favorisProvider).valueOrNull ?? const <String>{};
    final liste = [
      for (final x in cours)
        if (!_favoris || favoris.contains(x.id)) x,
    ];
    if (liste.isEmpty) {
      return [
        EtatVide(
            icone: _favoris ? Icons.star_rounded : Icons.folder_rounded,
            titre: _favoris ? t('Aucun favori') : t('Aucun document'),
            message: _favoris
                ? t('Touchez l\'étoile d\'un support pour le retrouver ici.')
                : null),
      ];
    }
    return [
      for (final x in liste) ...[
        TitreSection(x.titre,
            action: widget.c.etudiant ? BoutonFavori(x.id) : null),
        const SizedBox(height: 6),
        if (x.fichiers.isEmpty && x.liens.isEmpty)
          Text(t('Texte seulement : lisez-le dans « Travaux ».'),
              style:
                  TextStyle(fontSize: 13, color: context.textSecondaryColor)),
        for (final f in x.fichiers) ...[
          LienFichier(f),
          const SizedBox(height: 8),
        ],
        for (final l in x.liens) ...[
          LienFichier(l, nom: l),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 14),
      ],
    ];
  }

  /// L'index ne contient que ce que la personne peut déjà ouvrir ; il est ici
  /// réduit aux supports de cette classe.
  List<Widget> _resultats(List<CoursModel> cours) {
    final ids = {for (final x in cours) x.id};
    final index = ref.watch(indexProvider);
    final resultats = ref.watch(resultatsRechercheProvider(_question));
    if (!index.hasValue || resultats.isLoading && !resultats.hasValue) {
      return const [
        Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator())),
      ];
    }
    final liste = [
      for (final r in resultats.valueOrNull ?? const <ResultatRecherche>[])
        if (ids.contains(r.passage.source.id.split('/').first)) r,
    ];
    return [
      if (liste.isEmpty)
        EtatVide(
            icone: Icons.search_off_rounded,
            titre: t('Aucun résultat dans cette classe')),
      for (final r in liste) CartePassage(r.passage, _question),
      EtatIndexation(index.requireValue),
    ];
  }
}
