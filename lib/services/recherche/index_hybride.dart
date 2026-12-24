import 'dart:typed_data';

import 'index_lexical.dart';
import 'langue_texte.dart';
import 'passage.dart';

double cosinus(Float32List a, Float32List b) {
  // Les vecteurs sont normalisés : le produit scalaire suffit.
  var s = 0.0;
  for (var i = 0; i < a.length; i++) {
    s += a[i] * b[i];
  }
  return s;
}

/// Réunit la recherche par mots et la recherche par le sens.
///
/// Les deux scores n'ont pas la même échelle : ce sont les rangs qui sont
/// combinés (Reciprocal Rank Fusion). Sans vecteurs, le résultat est celui de
/// la recherche par mots.
class IndexHybride {
  final IndexLexical lexical;
  final Map<Passage, Float32List> vecteurs;

  const IndexHybride(this.lexical, [this.vecteurs = const {}]);

  /// En dessous, le modèle ne voit pas de rapport entre question et passage.
  /// Valeurs choisies sur le jeu d'évaluation, contrôlées sur un second jeu,
  /// voir `docs/IA.md`.
  static const seuilSens = 0.75;
  static const _ecart = 0.04;
  static const _k = 60;

  /// Passages classés par le sens.
  ///
  /// Le modèle rapproche d'abord les textes de même langue : une question en
  /// arabe préfère un passage arabe hors sujet au bon passage en français. La
  /// moitié de la similarité moyenne de chaque langue est donc retirée.
  List<(Passage, double)> _parSens(Float32List question) {
    final parLangue = <String, List<(Passage, double)>>{};
    for (final MapEntry(key: p, value: v) in vecteurs.entries) {
      (parLangue[langueDe(p.texte)] ??= []).add((p, cosinus(question, v)));
    }
    return [
      for (final groupe in parLangue.values)
        if (groupe.fold(0.0, (s, e) => s + e.$2) / groupe.length
            case final moyenne)
          for (final (p, c) in groupe)
            if (c >= seuilSens) (p, c - moyenne / 2),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  List<ResultatRecherche> chercher(String question,
      {Float32List? vecteur, int limite = 30}) {
    final mots = lexical.chercher(question, limite: 50);
    if (vecteur == null || vecteurs.isEmpty) return mots.take(limite).toList();
    final sens = _parSens(vecteur);
    final scores = <Passage, double>{};
    void ajouter(Iterable<(Passage, double)> classement) {
      for (final (rang, (p, poids)) in classement.indexed) {
        scores.update(p, (v) => v + poids / (_k + rang),
            ifAbsent: () => poids / (_k + rang));
      }
    }

    // Un passage qui ne partage qu'un mot banal avec la question pèse moins
    // qu'un passage qui les contient tous.
    ajouter(mots.map((r) => (r.passage, r.couverture)));
    if (sens.isNotEmpty) {
      final plancher = sens.first.$2 - _ecart;
      ajouter([
        for (final s in sens.take(10))
          if (s.$2 >= plancher) (s.$1, 1),
      ]);
    }
    final couverture = {for (final r in mots) r.passage: r.couverture};
    return ([
      for (final e in scores.entries)
        ResultatRecherche(e.key, e.value, couverture: couverture[e.key] ?? 0),
    ]..sort((a, b) => b.score.compareTo(a.score)))
        .take(limite)
        .toList();
  }
}
