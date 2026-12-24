import 'parse.dart';

/// Document affiché tel quel par la console et l'administration : contrat,
/// facture, demande… Ces documents ne sont écrits que par le serveur ; l'écran
/// les lit sans les transformer.
class Fiche {
  final String id;
  final Map<String, dynamic> donnees;
  const Fiche(this.id, this.donnees);

  /// Depuis une réponse du serveur, où l'identifiant est dans le document.
  factory Fiche.reponse(Object? v) {
    final m = v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    return Fiche(m['id']?.toString() ?? '', m);
  }

  static List<Fiche> liste(Object? v) =>
      [for (final m in lireMaps(v)) Fiche.reponse(m)];

  /// Champ désigné par son chemin : « client.email ».
  Object? champ(String chemin) {
    Object? v = donnees;
    for (final c in chemin.split('.')) {
      if (v is! Map) return null;
      v = v[c];
    }
    return v;
  }

  String texte(String chemin) => champ(chemin)?.toString() ?? '';
  int entier(String chemin) => lireInt(champ(chemin)) ?? 0;
  int? entierOuNul(String chemin) => lireInt(champ(chemin));
  bool oui(String chemin) => champ(chemin) == true;
  DateTime? date(String chemin) => lireDate(champ(chemin))?.toLocal();
  List<String> textes(String chemin) => lireTextes(champ(chemin));
  List<Fiche> fiches(String chemin) => liste(champ(chemin));
  Fiche sous(String chemin) => Fiche.reponse(champ(chemin));
}
