import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

class EdtModel {
  final String id;
  final String filiere;
  final String niveau;
  final DateTime semaineDu;
  final int version;
  final bool estActuelle;
  final List<Map<String, dynamic>> creneaux;
  final String? motifModif;
  final DateTime? publieAt;

  const EdtModel({
    required this.id,
    required this.filiere,
    required this.niveau,
    required this.semaineDu,
    required this.version,
    required this.estActuelle,
    required this.creneaux,
    this.motifModif,
    this.publieAt,
  });

  factory EdtModel.fromMap(Map<String, dynamic> map, String docId) {
    return EdtModel(
      id: docId,
      filiere: map['filiere'] ?? '',
      niveau: map['niveau'] ?? '',
      semaineDu: lireDate(map['semaineDu']) ?? dateInconnue,
      version: lireInt(map['version']) ?? 1,
      estActuelle: map['estActuelle'] ?? false,
      creneaux: lireMaps(map['creneaux']),
      motifModif: map['motifModif'],
      publieAt: lireDate(map['publieAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'filiere': filiere,
        'niveau': niveau,
        'semaineDu': Timestamp.fromDate(semaineDu),
        'version': version,
        'estActuelle': estActuelle,
        'creneaux': creneaux,
        if (motifModif != null) 'motifModif': motifModif,
        if (publieAt != null) 'publieAt': Timestamp.fromDate(publieAt!),
      };
}
