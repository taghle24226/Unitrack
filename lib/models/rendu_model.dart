import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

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
  final DateTime? corrigeAt;

  /// Copies dénormalisées : elles évitent une lecture par rendu dans la liste
  /// de correction et servent aux règles de sécurité.
  final String enseignantId;
  final String matiereId;
  final String etudiantNom;
  final String devoirTitre;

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
    this.corrigeAt,
    this.enseignantId = '',
    this.matiereId = '',
    this.etudiantNom = '',
    this.devoirTitre = '',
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
      note: lireDouble(map['note']),
      feedback: map['feedback'],
      rendusAt: lireDate(map['rendusAt']),
      corrigeAt: lireDate(map['corrigeAt']),
      enseignantId: map['enseignantId'] ?? '',
      matiereId: map['matiereId'] ?? '',
      etudiantNom: map['etudiantNom'] ?? '',
      devoirTitre: map['devoirTitre'] ?? '',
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
        if (corrigeAt != null) 'corrigeAt': Timestamp.fromDate(corrigeAt!),
        'enseignantId': enseignantId,
        'matiereId': matiereId,
        'etudiantNom': etudiantNom,
        'devoirTitre': devoirTitre,
      };
}
