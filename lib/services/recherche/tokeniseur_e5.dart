import 'dart:convert';
import 'dart:typed_data';

import 'package:characters/characters.dart';

/// Découpage en jetons de `multilingual-e5-small` (XLM-RoBERTa), lu dans le
/// fichier officiel `sentencepiece.bpe.model`. Vérifié jeton par jeton contre
/// la bibliothèque `tokenizers` de Hugging Face.
class TokeniseurE5 {
  static const debut = 0, remplissage = 1, fin = 2, inconnu = 3;

  final Map<String, (int, double)> _pieces;
  final int _longueurMax;
  final double _scoreInconnu;
  final _Normaliseur _normaliseur;

  TokeniseurE5._(
      this._pieces, this._longueurMax, this._scoreInconnu, this._normaliseur);

  factory TokeniseurE5(Uint8List modele) {
    final pieces = <String, (int, double)>{};
    var rang = 0, longueur = 0;
    var minimum = 0.0;
    Uint8List? table;
    for (final (champ, valeur) in _Protobuf.champs(modele)) {
      if (champ == 1) {
        var piece = '';
        var score = 0.0;
        var type = 1;
        for (final (c, v) in _Protobuf.champs(valeur as Uint8List)) {
          if (c == 1) piece = utf8.decode(v as Uint8List);
          if (c == 2) score = v as double;
          if (c == 3) type = v as int;
        }
        // Les trois premières pièces du fichier sont spéciales, et l'ordre des
        // suivantes est décalé d'un rang dans le modèle.
        if (type == 1) {
          pieces[piece] = (rang + 1, score);
          if (piece.length > longueur) longueur = piece.length;
          if (score < minimum) minimum = score;
        }
        rang++;
      } else if (champ == 3) {
        for (final (c, v) in _Protobuf.champs(valeur as Uint8List)) {
          if (c == 2) table = v as Uint8List;
        }
      }
    }
    if (pieces.isEmpty || table == null) {
      throw const FormatException('Fichier de jetons invalide');
    }
    return TokeniseurE5._(pieces, longueur, minimum - 10, _Normaliseur(table));
  }

  /// Jetons de [texte], bornes comprises, coupés à [maximum].
  List<int> encoder(String texte, {int maximum = 512}) {
    var propre = _normaliseur
        .appliquer(texte)
        .replaceAll(RegExp(' {2,}'), ' ')
        .replaceAll(' ', '▁');
    final jetons = <int>[debut];
    if (propre.isNotEmpty) {
      if (!propre.startsWith('▁')) propre = '▁$propre';
      for (final mot in RegExp('▁[^▁]*').allMatches(propre)) {
        jetons.addAll(_mot(mot[0]!));
        if (jetons.length >= maximum) break;
      }
    }
    return [...jetons.take(maximum - 1), fin];
  }

  /// Meilleur découpage d'un mot (Viterbi).
  List<int> _mot(String mot) {
    final bornes = [0];
    for (final r in mot.runes) {
      bornes.add(bornes.last + (r > 0xffff ? 2 : 1));
    }
    final n = bornes.length;
    final scores = List.filled(n, double.negativeInfinity)..[0] = 0;
    final depuis = List.filled(n, 0);
    final ids = List.filled(n, inconnu);
    for (var i = 0; i < n - 1; i++) {
      for (var j = i + 1; j < n; j++) {
        if (bornes[j] - bornes[i] > _longueurMax) break;
        final piece = _pieces[mot.substring(bornes[i], bornes[j])];
        final score = piece?.$2 ?? (j == i + 1 ? _scoreInconnu : null);
        if (score == null || scores[i] + score <= scores[j]) continue;
        scores[j] = scores[i] + score;
        depuis[j] = i;
        ids[j] = piece?.$1 ?? inconnu;
      }
    }
    final sortie = <int>[];
    for (var j = n - 1; j > 0; j = depuis[j]) {
      // Des caractères inconnus qui se suivent ne forment qu'un jeton.
      if (ids[j] == inconnu && sortie.isNotEmpty && sortie.last == inconnu) {
        continue;
      }
      sortie.add(ids[j]);
    }
    return sortie.reversed.toList();
  }
}

/// Table de normalisation compilée de SentencePiece : un arbre de préfixes en
/// double tableau, suivi des textes de remplacement.
class _Normaliseur {
  final Uint32List _arbre;
  final Uint8List _textes;

  factory _Normaliseur(Uint8List table) {
    final vue = ByteData.sublistView(table);
    final taille = vue.getUint32(0, Endian.little);
    return _Normaliseur._(
      Uint32List.fromList([
        for (var i = 0; i < taille; i += 4) vue.getUint32(4 + i, Endian.little),
      ]),
      Uint8List.sublistView(table, 4 + taille),
    );
  }
  _Normaliseur._(this._arbre, this._textes);

  static int _decalage(int u) => (u >> 10) << ((u & 0x200) >> 6);

  String? _remplacement(String morceau) {
    var position = _decalage(_arbre[0]);
    for (final c in utf8.encode(morceau)) {
      if (c == 0) return null;
      position ^= c;
      if (position >= _arbre.length) return null;
      final u = _arbre[position];
      if (u & 0x800000ff != c) return null;
      position ^= _decalage(u);
      if (u & 0x100 != 0) {
        final debut = _arbre[position] & 0x7fffffff;
        var fin = debut;
        while (fin < _textes.length && _textes[fin] != 0) {
          fin++;
        }
        return utf8.decode(Uint8List.sublistView(_textes, debut, fin));
      }
    }
    return null;
  }

  String appliquer(String texte) {
    final sortie = StringBuffer();
    for (final g in texte.characters) {
      final entier = utf8.encode(g).length < 6 ? _remplacement(g) : null;
      if (entier != null) {
        sortie.write(entier);
        continue;
      }
      for (final r in g.runes) {
        final c = String.fromCharCode(r);
        sortie.write(_remplacement(c) ?? c);
      }
    }
    return sortie.toString();
  }
}

/// Lecture minimale du format Protocol Buffers.
abstract final class _Protobuf {
  static Iterable<(int, Object)> champs(Uint8List d) sync* {
    var i = 0;
    int entier() {
      var v = 0, decalage = 0;
      while (true) {
        final o = d[i++];
        v |= (o & 0x7f) << decalage;
        if (o < 0x80) return v;
        decalage += 7;
      }
    }

    while (i < d.length) {
      final cle = entier();
      final champ = cle >> 3;
      switch (cle & 7) {
        case 0:
          yield (champ, entier());
        case 1:
          i += 8;
        case 2:
          final n = entier();
          yield (champ, Uint8List.sublistView(d, i, i += n));
        case 5:
          yield (
            champ,
            ByteData.sublistView(d, i, i += 4).getFloat32(0, Endian.little)
          );
        default:
          throw const FormatException('Fichier de jetons invalide');
      }
    }
  }
}
