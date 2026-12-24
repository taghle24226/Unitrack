import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../core/config/app_config.dart';

/// Refus motivé du serveur. [cle] choisit le message traduit.
class RefusBackend implements Exception {
  final String cle, message;
  const RefusBackend(this.cle, this.message);

  @override
  String toString() => message;
}

/// Opérations réservées au serveur : rôles, inscriptions, classes, contrats,
/// factures et paiements. L'application ne les écrit jamais directement.
abstract class Backend {
  Future<Map<String, dynamic>> appeler(String action,
      [Map<String, Object?> donnees = const {}]);

  /// Adresse de lecture d'un fichier, valable cinq minutes.
  Uri lien(String billet);
}

class BackendFirebase implements Backend {
  static const region = 'europe-west1';
  final FirebaseFunctions Function() _fonctions;
  final String _projet;
  BackendFirebase(this._fonctions, this._projet);

  @override
  Future<Map<String, dynamic>> appeler(String action,
      [Map<String, Object?> donnees = const {}]) async {
    try {
      final r = await _fonctions()
          .httpsCallable('api',
              options:
                  HttpsCallableOptions(timeout: const Duration(seconds: 60)))
          .call<Object?>({'action': action, 'donnees': donnees});
      return _texte(r.data);
    } on FirebaseFunctionsException catch (e) {
      final d = e.details;
      if (d is Map && d['cle'] is String) {
        throw RefusBackend(d['cle'] as String, e.message ?? '');
      }
      rethrow;
    }
  }

  @override
  Uri lien(String billet) => (AppConfig.emulateurs
          ? Uri.parse(
              'http://${AppConfig.hoteEmulateurs}:5001/$_projet/$region/fichier')
          : Uri.parse('https://$region-$_projet.cloudfunctions.net/fichier'))
      .replace(queryParameters: {'billet': billet});

  static Map<String, dynamic> _texte(Object? v) =>
      v is Map ? v.map((k, x) => MapEntry('$k', _valeur(x))) : const {};

  static Object? _valeur(Object? v) => switch (v) {
        Map() => _texte(v),
        List() => [for (final x in v) _valeur(x)],
        _ => v,
      };

  @visibleForTesting
  static Map<String, dynamic> convertir(Object? v) => _texte(v);
}
