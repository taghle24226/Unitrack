import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

class ResultatModel {
  final String id;
  final String etudiantId;
  final String semestre;
  final String anneeUniv;
  final double moyenneGenerale;
  final String mention;
  final String statut;
  final bool publie;
  final bool verrouille;
  final DateTime? publieAt;

  /// Crédits acquis sur le semestre.
  final int credits;

  /// Détail par matière figé à la publication : le bulletin ne change pas si
  /// une note est modifiée ensuite.
  final List<Map<String, dynamic>> lignes;

  const ResultatModel({
    required this.id,
    required this.etudiantId,
    required this.semestre,
    required this.anneeUniv,
    required this.moyenneGenerale,
    required this.mention,
    required this.statut,
    required this.publie,
    required this.verrouille,
    this.publieAt,
    this.credits = 0,
    this.lignes = const [],
  });

  factory ResultatModel.fromMap(Map<String, dynamic> map, String docId) {
    return ResultatModel(
      id: docId,
      etudiantId: map['etudiantId'] ?? '',
      semestre: map['semestre'] ?? '',
      anneeUniv: map['anneeUniv'] ?? '',
      moyenneGenerale: lireDouble(map['moyenneGenerale']) ?? 0,
      mention: map['mention'] ?? 'Insuffisant',
      statut: map['statut'] ?? 'en_attente',
      publie: map['publie'] ?? false,
      verrouille: map['verrouille'] ?? false,
      publieAt: lireDate(map['publieAt']),
      credits: lireInt(map['credits']) ?? 0,
      lignes: lireMaps(map['lignes']),
    );
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'semestre': semestre,
        'anneeUniv': anneeUniv,
        'moyenneGenerale': moyenneGenerale,
        'mention': mention,
        'statut': statut,
        'publie': publie,
        'verrouille': verrouille,
        'credits': credits,
        'lignes': lignes,
        if (publieAt != null) 'publieAt': Timestamp.fromDate(publieAt!),
      };
}
