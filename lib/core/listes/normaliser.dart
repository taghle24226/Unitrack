/// Prépare un texte cherché comme le serveur prépare les dossiers
/// (functions/src/noyau/recherche.ts). `test/donnees/recherche.json` est commun aux
/// deux : une différence rendrait des dossiers introuvables.
String normaliser(String s) {
  final sortie = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final c = String.fromCharCode(r);
    sortie.write(_sansAccent[c] ?? c);
  }
  return sortie
      .toString()
      .replaceAll(RegExp('[\\p{M}\u0640]', unicode: true), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}@.]+', unicode: true), ' ')
      .trim();
}

const _familles = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ď',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥ',
  'i': 'ìíîïĩīĭį',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľ',
  'n': 'ñńņň',
  'o': 'òóôõöōŏőơ',
  'r': 'ŕŗř',
  's': 'śŝşšș',
  't': 'ţťț',
  'u': 'ùúûüũūŭůűųư',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
  // L'arabe s'écrit souvent sans hamza ni points finaux.
  'ا': 'أإآ',
  'و': 'ؤ',
  'ي': 'ئى',
  'ه': 'ة',
};

final _sansAccent = {
  for (final e in _familles.entries)
    for (final r in e.value.runes) String.fromCharCode(r): e.key,
  'º': 'o',
  'ª': 'a',
};

/// Mot-clé envoyé dans la requête. Vide : pas de recherche.
String motCle(String saisie) {
  final n = normaliser(saisie);
  return (n.length > 40 ? n.substring(0, 40) : n).trimRight();
}
