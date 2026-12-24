import 'dart:math';

import 'passage.dart';

class ResultatRecherche {
  final Passage passage;
  final double score;

  /// Part des mots de la question présents dans le passage, de 0 à 1.
  final double couverture;
  const ResultatRecherche(this.passage, this.score, {this.couverture = 0});
}

/// Mots comparables d'une langue à l'autre écriture : sans accents, sans
/// voyelles brèves arabes, sans pluriel courant.
abstract final class Mots {
  static const _accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', 'å': 'a', //
    'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i',
    'í': 'i', 'ì': 'i', 'ñ': 'n', 'ô': 'o', 'ö': 'o', 'ó': 'o', 'ò': 'o',
    'õ': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u', 'ÿ': 'y', 'œ': 'oe',
    'æ': 'ae', 'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ى': 'ي', 'ة': 'ه',
    'ؤ': 'و', 'ئ': 'ي',
  };
  static final _signes = RegExp('[\u0300-\u036f\u064b-\u065f\u0670\u0640]');
  static final _mot = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  static final _arabe = RegExp('[\u0600-\u06ff]');

  static const _vides = {
    // Français
    'le', 'la', 'les', 'un', 'une', 'des', 'de', 'du', 'et', 'ou', 'en', 'au',
    'aux', 'ce', 'ces', 'cet', 'cette', 'est', 'sont', 'a', 'dans', 'par',
    'pour', 'sur', 'avec', 'que', 'qui', 'quoi', 'quel', 'quelle', 'quels',
    'quelles', 'comment', 'pourquoi', 'il', 'elle', 'on', 'se', 'sa', 'son',
    'ses', 'l', 'd', 'c', 's', 'n', 'qu', 'ne', 'pas', 'plus', 'y', 'quand',
    'combien', 'fait', 'faire', 'peut', 'doit', 'je', 'mon', 'ma', 'mes',
    // Anglais
    'the', 'an', 'of', 'to', 'in', 'is', 'are', 'and', 'or', 'for', 'with',
    'what', 'which', 'who', 'how', 'why', 'when', 'does', 'do', 'it', 'its',
    'by', 'from', 'this', 'that', 'be', 'at', 'as', 'can', 'many', 'my',
    // Arabe
    'في', 'من', 'على', 'الى', 'عن', 'ما', 'ماذا', 'هو', 'هي', 'هل', 'كيف',
    'لماذا', 'متي', 'اين', 'التي', 'الذي', 'هذا', 'هذه', 'ذلك', 'ان', 'او',
    'كم', 'مع', 'و', 'ثم', 'كل',
  };

  static String _sansSignes(String s) {
    final b = StringBuffer();
    for (final r in s.toLowerCase().replaceAll(_signes, '').runes) {
      final c = String.fromCharCode(r);
      b.write(_accents[c] ?? c);
    }
    return b.toString();
  }

  static String _racine(String mot) {
    if (_arabe.hasMatch(mot)) {
      for (final p in const ['وال', 'بال', 'كال', 'فال', 'لل', 'ال']) {
        if (mot.length > p.length + 2 && mot.startsWith(p)) {
          return mot.substring(p.length);
        }
      }
      return mot;
    }
    var m = mot;
    if (m.length > 3 && (m.endsWith('s') || m.endsWith('x'))) {
      m = m.substring(0, m.length - 1);
    }
    if (m.length > 3 && m.endsWith('e')) m = m.substring(0, m.length - 1);
    return m;
  }

  static List<String> de(String texte) => [
        for (final m in _mot.allMatches(_sansSignes(texte)))
          if (!_vides.contains(m[0])) _racine(m[0]!),
      ];

  /// Parties de [texte] qui répondent à [question], pour les mettre en valeur.
  static List<(int, int)> positions(String texte, String question) {
    final voulus = de(question).toSet();
    return [
      for (final m in _mot.allMatches(texte))
        if (de(m[0]!).any((mot) =>
            voulus.contains(mot) ||
            voulus.any((v) => v.length > 2 && mot.startsWith(v))))
          (m.start, m.end),
    ];
  }
}

/// Recherche par mots (BM25), en mémoire et sans modèle.
class IndexLexical {
  final List<Passage> passages;
  final _index = <String, Map<int, double>>{};
  final _longueurs = <int>[];
  late final double _moyenne;
  late final List<String> _vocabulaire;

  IndexLexical(this.passages) {
    for (final (i, p) in passages.indexed) {
      final poids = <String, double>{};
      void compter(String texte, double valeur) {
        for (final mot in Mots.de(texte)) {
          poids.update(mot, (v) => v + valeur, ifAbsent: () => valeur);
        }
      }

      compter(p.texte, 1);
      compter(p.section, 1.5);
      compter(p.source.titre, 2);
      compter(p.source.matiere, 0.5);
      _longueurs.add(Mots.de(p.texte).length);
      poids.forEach((mot, v) => (_index[mot] ??= {})[i] = v);
    }
    _moyenne = _longueurs.isEmpty
        ? 1
        : max(1, _longueurs.reduce((a, b) => a + b) / _longueurs.length);
    _vocabulaire = _index.keys.toList()..sort();
  }

  /// Mots de l'index commençant par [debut], pour une saisie en cours.
  Iterable<String> _completions(String debut) sync* {
    var bas = 0, haut = _vocabulaire.length;
    while (bas < haut) {
      final milieu = (bas + haut) ~/ 2;
      _vocabulaire[milieu].compareTo(debut) < 0
          ? bas = milieu + 1
          : haut = milieu;
    }
    for (var i = bas, n = 0;
        i < _vocabulaire.length && n < 20 && _vocabulaire[i].startsWith(debut);
        i++, n++) {
      yield _vocabulaire[i];
    }
  }

  List<ResultatRecherche> chercher(String question, {int limite = 30}) {
    const k1 = 1.4, b = 0.6;
    final mots = Mots.de(question).toSet();
    if (mots.isEmpty) return const [];
    final scores = <int, double>{};
    final trouves = <int, int>{};
    for (final mot in mots) {
      // Un mot exact l'emporte sur un mot qui commence pareil.
      final meilleurs = <int, double>{};
      for (final candidat in {mot, if (mot.length > 2) ..._completions(mot)}) {
        final postes = _index[candidat];
        if (postes == null) continue;
        final idf = log(1 +
            (passages.length - postes.length + 0.5) / (postes.length + 0.5));
        final facteur = candidat == mot ? 1.0 : 0.6;
        postes.forEach((i, tf) {
          final s = facteur *
              idf *
              tf *
              (k1 + 1) /
              (tf + k1 * (1 - b + b * _longueurs[i] / _moyenne));
          if (s > (meilleurs[i] ?? 0)) meilleurs[i] = s;
        });
      }
      meilleurs.forEach((i, s) {
        scores.update(i, (v) => v + s, ifAbsent: () => s);
        trouves.update(i, (v) => v + 1, ifAbsent: () => 1);
      });
    }
    final resultats = [
      for (final e in scores.entries)
        ResultatRecherche(passages[e.key], e.value,
            couverture: trouves[e.key]! / mots.length),
    ]..sort((x, y) => y.score.compareTo(x.score));
    return resultats.take(limite).toList();
  }
}
