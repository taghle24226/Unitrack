import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

class AbsenceModel {
  final String id;
  final String etudiantId;
  final String matiereId;
  final DateTime date;
  final bool justifiee;

  const AbsenceModel({
    required this.id,
    required this.etudiantId,
    required this.matiereId,
    required this.date,
    required this.justifiee,
  });

  factory AbsenceModel.fromMap(Map<String, dynamic> map, String docId) {
    return AbsenceModel(
      id: docId,
      etudiantId: map['etudiantId'] ?? '',
      matiereId: map['matiereId'] ?? '',
      date: lireDate(map['date']) ?? dateInconnue,
      justifiee: map['justifiee'] ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'matiereId': matiereId,
        'date': Timestamp.fromDate(date),
        'justifiee': justifiee,
      };
}
