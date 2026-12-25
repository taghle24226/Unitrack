import '../l10n/langue.dart';

/// Devises acceptées et leurs décimales comptables. Miroir de
/// `functions/src/facturation/argent.ts` ; un test compare les deux.
const decimalesDevise = <String, int>{
  'MRU': 2, 'EUR': 2, 'USD': 2, 'DZD': 2, 'MAD': 2, 'TND': 3, 'XOF': 0, //
  'XAF': 0,
};

int _facteur(String devise) {
  var f = 1;
  for (var i = 0; i < (decimalesDevise[devise] ?? 2); i++) {
    f *= 10;
  }
  return f;
}

String _milliers(int n) =>
    '$n'.replaceAllMapped(RegExp(r'(?<=\d)(?=(?:\d{3})+$)'), (_) => '\u202F');

/// « 12 345,50 MRU ». [montant] est un entier dans la plus petite unité : aucun
/// calcul en virgule flottante.
String montantTexte(int montant, String devise) {
  final f = _facteur(devise);
  final absolu = montant.abs();
  final reste = absolu % f;
  final decimales = reste == 0
      ? ''
      : ',${'$reste'.padLeft(decimalesDevise[devise] ?? 2, '0')}';
  return valeurLtr('${montant < 0 ? '−' : ''}'
      '${_milliers(absolu ~/ f)}$decimales\u00A0$devise');
}

/// Lit « 12 345,50 ». `null` si la saisie n'est pas un montant, ou compte plus
/// de décimales que la devise.
int? lireMontant(String saisie, String devise) {
  final texte =
      saisie.replaceAll(RegExp(r'[\s\u00A0\u202F]'), '').replaceAll(',', '.');
  final m = RegExp(r'^(\d{1,10})(?:\.(\d+))?$').firstMatch(texte);
  if (m == null) return null;
  final n = decimalesDevise[devise] ?? 2;
  final decimales = m[2] ?? '';
  if (decimales.length > n) return null;
  return int.parse(m[1]!) * _facteur(devise) +
      (n == 0 ? 0 : int.parse(decimales.padRight(n, '0')));
}

/// Texte à remettre dans un champ de saisie : « 12345,50 ».
String montantSaisie(int montant, String devise) {
  final f = _facteur(devise);
  final reste = montant % f;
  return reste == 0
      ? '${montant ~/ f}'
      : '${montant ~/ f},${'$reste'.padLeft(decimalesDevise[devise] ?? 2, '0')}';
}
