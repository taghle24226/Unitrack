import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

class NoteModel {
  final String id;
  final String etudiantId;
  final String matiereId;
  final double? td;
  final double? tp;
  final double? examen;
  final double? moyenne;
  final DateTime? updatedAt;

  const NoteModel({
    required this.id,
    required this.etudiantId,
    required this.matiereId,
    this.td,
    this.tp,
    this.examen,
    this.moyenne,
    this.updatedAt,
  });

  bool get estVide => td == null && tp == null && examen == null;

  factory NoteModel.fromMap(Map<String, dynamic> map, String docId) {
    return NoteModel(
      id: docId,
      etudiantId: map['etudiantId'] ?? '',
      matiereId: map['matiereId'] ?? '',
      td: lireDouble(map['td']),
      tp: lireDouble(map['tp']),
      examen: lireDouble(map['examen']),
      moyenne: lireDouble(map['moyenne']),
      updatedAt: lireDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'matiereId': matiereId,
        if (td != null) 'td': td,
        if (tp != null) 'tp': tp,
        if (examen != null) 'examen': examen,
        if (moyenne != null) 'moyenne': moyenne,
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      };
}
