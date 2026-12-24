import 'dart:convert';
import 'dart:typed_data';

/// Fichier CSV lisible par un tableur : séparateur « ; », encodage signalé.
///
/// Un texte saisi par quelqu'un et commençant par `=`, `+`, `-` ou `@` serait
/// exécuté comme une formule à l'ouverture : une apostrophe l'en empêche.
Uint8List csv(List<String> colonnes, Iterable<List<Object?>> lignes) {
  String cellule(Object? v) {
    if (v is num) return '$v';
    var s = v?.toString() ?? '';
    if (RegExp(r'^[=+\-@\t\r]').hasMatch(s)) s = "'$s";
    return RegExp('[;"\n\r]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  return utf8.encode('\uFEFF${[
    for (final l in [colonnes, ...lignes]) l.map(cellule).join(';'),
  ].join('\r\n')}\r\n');
}

/// Lit un CSV collé ou choisi : séparateur `;`, `,` ou tabulation, guillemets
/// acceptés. La première ligne contient les titres, rendus en minuscules.
(List<String>, List<List<String>>) lireCsv(String texte) {
  final source = texte.replaceFirst('\uFEFF', '');
  final premiere = source.split('\n').first;
  final separateur = [';', '\t', ',']
      .reduce((a, b) => _compte(premiere, b) > _compte(premiere, a) ? b : a);
  final lignes = <List<String>>[];
  var ligne = <String>[], champ = StringBuffer(), entre = false;
  void finChamp() {
    ligne.add('$champ'.trim());
    champ = StringBuffer();
  }

  void finLigne() {
    finChamp();
    if (ligne.any((c) => c.isNotEmpty)) lignes.add(ligne);
    ligne = [];
  }

  for (var i = 0; i < source.length; i++) {
    final c = source[i];
    if (entre) {
      if (c != '"') {
        champ.write(c);
      } else if (i + 1 < source.length && source[i + 1] == '"') {
        champ.write('"');
        i++;
      } else {
        entre = false;
      }
    } else if (c == '"' && '$champ'.trim().isEmpty) {
      entre = true;
    } else if (c == separateur) {
      finChamp();
    } else if (c == '\n') {
      finLigne();
    } else if (c != '\r') {
      champ.write(c);
    }
  }
  finLigne();
  if (lignes.isEmpty) return (const [], const []);
  return (
    [for (final t in lignes.first) t.toLowerCase()],
    lignes.skip(1).toList()
  );
}

int _compte(String s, String c) => s.split(c).length - 1;
