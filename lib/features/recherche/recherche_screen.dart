import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/widgets/ui.dart';
import '../../services/recherche/index_lexical.dart';
import '../../services/recherche/passage.dart';
import 'passage_widgets.dart';

/// Recherche dans les cours, devoirs et documents accessibles.
class RechercheScreen extends ConsumerStatefulWidget {
  const RechercheScreen({super.key});

  @override
  ConsumerState<RechercheScreen> createState() => _RechercheScreenState();
}

class _RechercheScreenState extends ConsumerState<RechercheScreen> {
  final _champ = TextEditingController();
  Timer? _attente;
  String _question = '';
  TypeSource? _type;

  @override
  void dispose() {
    _attente?.cancel();
    _champ.dispose();
    super.dispose();
  }

  void _saisie(String texte) {
    _attente?.cancel();
    _attente = Timer(const Duration(milliseconds: 250),
        () => setState(() => _question = texte.trim()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barreApp(t('Recherche'), accueil: AppRoutes.splash),
        body: Column(children: [
          Padding(
            padding: margesPage(context).copyWith(bottom: 8),
            child: TextField(
              controller: _champ,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _saisie,
              onSubmitted: (v) {
                _attente?.cancel();
                setState(() => _question = v.trim());
              },
              decoration: InputDecoration(
                labelText: t('Notion, question ou titre'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: VueAsync(
              valeur: ref.watch(indexProvider),
              reessayer: () => ref.invalidate(contenusProvider),
              contenu: _contenu,
            ),
          ),
        ]),
      );

  Widget _contenu(EtatIndex etat) {
    final resultats = ref.watch(resultatsRechercheProvider(_question));
    // La question précédente reste affichée pendant le calcul de la nouvelle.
    final liste = _parSource(resultats.valueOrNull ?? const []);
    final visibles = [
      for (final r in liste)
        if (_type == null || r.passage.source.type == _type) r,
    ];
    final presents = {for (final r in liste) r.passage.source.type};
    return ListView(
      padding: margesPage(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (presents.length > 1) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final type in [null, ...TypeSource.values])
              if (type == null || presents.contains(type))
                ChoiceChip(
                  label: Text(type == null ? t('Tous') : nomTypeSource(type)),
                  selected: _type == type,
                  onSelected: (_) => setState(() => _type = type),
                ),
          ]),
          const SizedBox(height: 12),
        ],
        if (_question.isEmpty)
          EtatVide(
            icone: Icons.manage_search_rounded,
            titre: t('Cherchez dans vos contenus'),
            message: t('Cours, devoirs et documents auxquels vous avez accès. '
                'Rien ne quitte l\'application.'),
          )
        else if (visibles.isEmpty && resultats.hasValue)
          EtatVide(
            icone: Icons.search_off_rounded,
            titre: t('Aucun résultat'),
            message: t('Essayez un autre mot ou une question plus courte.'),
          )
        else
          for (final r in visibles)
            CartePassage(r.passage, _question, parSens: r.couverture == 0),
        EtatIndexation(etat),
      ],
    );
  }

  /// Deux extraits au plus par source, pour laisser voir les autres.
  static List<ResultatRecherche> _parSource(List<ResultatRecherche> liste) {
    final vus = <String, int>{};
    return [
      for (final r in liste)
        if (vus.update(r.passage.source.id, (n) => n + 1, ifAbsent: () => 1) <=
            2)
          r,
    ];
  }
}

/// Ce que la recherche couvre, et ce qu'elle ne peut pas lire.
class EtatIndexation extends ConsumerWidget {
  final EtatIndex etat;
  const EtatIndexation(this.etat, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passages = etat.index.lexical.passages.length;
    final style = TextStyle(fontSize: 12, color: context.textSecondaryColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (etat.enAttente > 0) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(semanticsLabel: t('Chargement')),
          const SizedBox(height: 8),
          Text(
              tn(etat.enAttente, '{n} document en cours de lecture',
                  '{n} documents en cours de lecture'),
              style: style),
        ],
        if (etat.encodes case final n? when n < passages) ...[
          const SizedBox(height: 8),
          Text(
              t('Recherche par le sens : {n} extraits prêts sur {total}.',
                  {'n': n, 'total': passages}),
              style: style),
        ],
        if (etat.ecartes.isNotEmpty) ...[
          const SizedBox(height: 16),
          TitreSection(t('Documents non indexés')),
          const SizedBox(height: 8),
          for (final (source, raison) in etat.ecartes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 18, color: context.textSecondaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        '${source.titre} — ${switch (raison) {
                          EtatDocument.scanne =>
                            t('document scanné non indexé'),
                          EtatDocument.nonPris =>
                            t('format non pris en charge'),
                          _ => t('lecture impossible'),
                        }}',
                        style: style),
                  ),
                ],
              ),
            ),
          if (etat.ecartes.any((e) => e.$2 == EtatDocument.illisible))
            TextButton(
              onPressed: ref.read(indexProvider.notifier).reessayer,
              child: Text(t('Réessayer')),
            ),
        ],
      ],
    );
  }
}
