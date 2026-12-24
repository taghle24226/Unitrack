import 'traductions_ar.dart';
import 'traductions_en.dart';

/// Langue de l'interface. Mise à jour par `UniTrackApp`, qui reconstruit alors
/// tous les écrans.
abstract final class Langue {
  static String courante = 'fr';

  static bool get arabe => courante == 'ar';
}

/// Traduit un texte de l'interface. Le texte français sert de clé : le code
/// reste lisible, et une traduction oubliée s'affiche en français.
///
/// Les valeurs entre accolades sont remplacées : `t('Bonjour {nom}', {'nom': n})`.
String t(String francais, [Map<String, Object?> valeurs = const {}]) {
  var texte = switch (Langue.courante) {
    'ar' => traductionsAr[francais],
    'en' => traductionsEn[francais],
    _ => null,
  };
  texte ??= francais;
  valeurs.forEach((cle, valeur) {
    // En arabe, un nom ou une date en caractères latins est isolé pour ne pas
    // perturber l'ordre de la phrase.
    final v = Langue.arabe ? '\u2068$valeur\u2069' : '$valeur';
    texte = texte!.replaceAll('{$cle}', v);
  });
  return texte!;
}

/// Valeur à lire de gauche à droite, même en arabe : « 13.42/20 », « +1.4 ».
String valeurLtr(String valeur) =>
    Langue.arabe ? '\u2066$valeur\u2069' : valeur;

/// Accord en nombre, `{n}` étant remplacé par [n].
String tn(int n, String un, String plusieurs,
        [Map<String, Object?> valeurs = const {}]) =>
    t((Langue.courante == 'fr' ? n < 2 : n == 1) ? un : plusieurs,
        {'n': n, ...valeurs});
