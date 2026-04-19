import 'package:cloud_firestore/cloud_firestore.dart';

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
      semaineDu: (map['semaineDu'] as Timestamp).toDate(),
      version: map['version'] ?? 1,
      estActuelle: map['estActuelle'] ?? false,
      creneaux: List<Map<String, dynamic>>.from(map['creneaux'] ?? []),
      motifModif: map['motifModif'],
      publieAt:
          map['publieAt'] != null ? (map['publieAt'] as Timestamp).toDate() : null,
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
