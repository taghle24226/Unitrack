/// Seuil ou note tels qu'ils sont enregistrés : 8,5 reste 8.5 et 10 reste 10.
String nombre(double v) {
  final texte = v.toStringAsFixed(2);
  return texte.contains('.')
      ? texte.replaceFirst(RegExp(r'\.?0+$'), '')
      : texte;
}

/// Moyenne à deux décimales. Si l'arrondi donnait l'impression que [seuil] est
/// atteint (9,996 affiché 10.00), la valeur est tronquée.
String moyenneTexte(double v, {double? seuil}) {
  final arrondie = v.toStringAsFixed(2);
  if (seuil != null && v < seuil - 1e-9 && double.parse(arrondie) >= seuil) {
    return ((v * 100).floorToDouble() / 100).toStringAsFixed(2);
  }
  return arrondie;
}
