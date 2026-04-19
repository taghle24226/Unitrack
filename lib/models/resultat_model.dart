import 'package:cloud_firestore/cloud_firestore.dart';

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
  });

  factory ResultatModel.fromMap(Map<String, dynamic> map, String docId) {
    return ResultatModel(
      id: docId,
      etudiantId: map['etudiantId'] ?? '',
      semestre: map['semestre'] ?? '',
      anneeUniv: map['anneeUniv'] ?? '',
      moyenneGenerale: (map['moyenneGenerale'] ?? 0.0).toDouble(),
      mention: map['mention'] ?? 'Insuffisant',
      statut: map['statut'] ?? 'en_attente',
      publie: map['publie'] ?? false,
      verrouille: map['verrouille'] ?? false,
      publieAt:
          map['publieAt'] != null ? (map['publieAt'] as Timestamp).toDate() : null,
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
        if (publieAt != null) 'publieAt': Timestamp.fromDate(publieAt!),
      };
}
