import 'package:cloud_firestore/cloud_firestore.dart';

enum StatutRendu { enCours, rendu, corrige }

class RenduModel {
  final String id;
  final String devoirId;
  final String etudiantId;
  final String? fichier;
  final String? texte;
  final StatutRendu statut;
  final double? note;
  final String? feedback;
  final DateTime? rendusAt;

  const RenduModel({
    required this.id,
    required this.devoirId,
    required this.etudiantId,
    this.fichier,
    this.texte,
    required this.statut,
    this.note,
    this.feedback,
    this.rendusAt,
  });

  factory RenduModel.fromMap(Map<String, dynamic> map, String docId) {
    return RenduModel(
      id: docId,
      devoirId: map['devoirId'] ?? '',
      etudiantId: map['etudiantId'] ?? '',
      fichier: map['fichier'],
      texte: map['texte'],
      statut: StatutRendu.values.firstWhere(
        (s) => s.name == map['statut'],
        orElse: () => StatutRendu.enCours,
      ),
      note: map['note']?.toDouble(),
      feedback: map['feedback'],
      rendusAt:
          map['rendusAt'] != null ? (map['rendusAt'] as Timestamp).toDate() : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'devoirId': devoirId,
        'etudiantId': etudiantId,
        if (fichier != null) 'fichier': fichier,
        if (texte != null) 'texte': texte,
        'statut': statut.name,
        if (note != null) 'note': note,
        if (feedback != null) 'feedback': feedback,
        if (rendusAt != null) 'rendusAt': Timestamp.fromDate(rendusAt!),
      };
}
