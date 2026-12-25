import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../core/config/app_config.dart';

/// Refus motivé du serveur. [cle] choisit le message traduit.
class RefusBackend implements Exception {
  final String cle, message;

  /// Même référence que la ligne du journal du serveur.
  final String reference;
  const RefusBackend(this.cle, this.message, {this.reference = ''});

  /// Dernier incident de cette session, proposé dans la demande d'aide.
  static String derniere = '';

  @override
  String toString() => message;
}

const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Forme acceptée par le serveur (functions/src/noyau/incident.ts).
final formeReference = RegExp(r'UT-[A-HJ-NP-Z2-9]{8}');

String nouvelleReference([Random? hasard]) {
  final h = hasard ?? Random.secure();
  return 'UT-${[for (var i = 0; i < 8; i++) _alphabet[h.nextInt(32)]].join()}';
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
    // Choisie ici : elle existe même si la réponse n'arrive jamais.
    final reference = nouvelleReference();
    try {
      final r = await _fonctions()
          .httpsCallable('api',
              options:
                  HttpsCallableOptions(timeout: const Duration(seconds: 60)))
          .call<Object?>({
        'action': action,
        'donnees': donnees,
        'reference': reference,
      });
      return _texte(r.data);
    } on FirebaseFunctionsException catch (e) {
      final d = e.details;
      if (d is Map && d['cle'] is String) {
        if (d['cle'] == 'interne') {
          RefusBackend.derniere = '${d['reference'] ?? reference}';
        }
        throw RefusBackend(d['cle'] as String, e.message ?? '',
            reference: '${d['reference'] ?? reference}');
      }
      // Le réseau a déjà son message ; le reste est un incident à signaler.
      if (e.code != 'internal' && e.code != 'unknown') rethrow;
      RefusBackend.derniere = reference;
      throw RefusBackend('interne', '', reference: reference);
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
