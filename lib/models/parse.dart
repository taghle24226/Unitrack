import 'package:cloud_firestore/cloud_firestore.dart';

/// Lecture tolérante des documents Firestore.
///
/// Un champ manquant ou d'un type inattendu ne doit jamais faire planter un
/// écran : ces fonctions renvoient alors `null` ou la valeur de repli.
DateTime? lireDate(Object? v) => switch (v) {
      Timestamp t => t.toDate(),
      DateTime d => d,
      String s => DateTime.tryParse(s),
      _ => null,
    };

/// Valeur de repli pour une date obligatoire absente du document.
final DateTime dateInconnue = DateTime.fromMillisecondsSinceEpoch(0);

double? lireDouble(Object? v) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s.replaceAll(',', '.')),
      _ => null,
    };

int? lireInt(Object? v) => lireDouble(v)?.round();

List<String> lireTextes(Object? v) =>
    v is List ? v.whereType<String>().toList() : const [];

List<Map<String, dynamic>> lireMaps(Object? v) => v is List
    ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
    : const [];
