final _arabe = RegExp('[\u0600-\u06ff]');
final _latin = RegExp('[a-zA-Z]');
final _mot = RegExp(r"[a-zà-ÿ]+");
const _francais = {
  'le', 'la', 'les', 'des', 'du', 'de', 'est', 'une', 'un', 'et', 'en', //
  'que', 'qui', 'dans', 'pour', 'par', 'sur', 'au', 'ce', 'se',
};
const _anglais = {
  'the', 'of', 'and', 'is', 'are', 'to', 'in', 'that', 'with', 'by', //
  'for', 'it', 'each', 'be', 'when', 'which', 'what', 'how', 'does', 'an',
};

/// Langue probable d'un texte de cours : « ar », « en » ou « fr ».
String langueDe(String texte) {
  if (_arabe.allMatches(texte).length > _latin.allMatches(texte).length) {
    return 'ar';
  }
  var fr = 0, en = 0;
  for (final m in _mot.allMatches(texte.toLowerCase())) {
    if (_francais.contains(m[0])) fr++;
    if (_anglais.contains(m[0])) en++;
  }
  return en > fr ? 'en' : 'fr';
}
