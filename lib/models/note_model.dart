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

  /// Année universitaire (« 2026-2027 »). Vide pour les notes enregistrées
  /// avant l'ajout de ce champ : voir `notesDePeriode`.
  final String anneeUniv;

  const NoteModel({
    required this.id,
    required this.etudiantId,
    required this.matiereId,
    this.td,
    this.tp,
    this.examen,
    this.moyenne,
    this.updatedAt,
    this.anneeUniv = '',
  });

  /// Sans année, l'identifiant est celui des anciennes versions.
  static String idDoc(String matiereId, String uid, [String annee = '']) =>
      annee.isEmpty ? '${matiereId}_$uid' : '${matiereId}_${uid}_$annee';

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
      anneeUniv: map['anneeUniv'] ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'matiereId': matiereId,
        if (td != null) 'td': td,
        if (tp != null) 'tp': tp,
        if (examen != null) 'examen': examen,
        if (moyenne != null) 'moyenne': moyenne,
        if (anneeUniv.isNotEmpty) 'anneeUniv': anneeUniv,
        if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
      };
}
