import 'package:uni_track/services/assistant/redacteur.dart';

/// Compte ce que le modèle propose, avant les vérifications de l'application.
class Observe implements Redacteur {
  final Redacteur _modele;
  Map<String, dynamic>? derniere;
  Observe(this._modele);
  @override
  Future<bool> disponible() => _modele.disponible();
  @override
  Future<Map<String, dynamic>> generer(
          {required String consigne,
          required String donnees,
          required Map<String, dynamic> schema,
          int longueurMax = 700}) async =>
      derniere = await _modele.generer(
          consigne: consigne,
          donnees: donnees,
          schema: schema,
          longueurMax: longueurMax);
}
