import 'package:cloud_firestore/cloud_firestore.dart';

class DevoirModel {
  final String id;
  final String matiereId;
  final String coursId;
  final String titre;
  final String consigne;
  final String? fichierConsigne;
  final DateTime deadline;
  final String typeNote;

  const DevoirModel({
    required this.id,
    required this.matiereId,
    required this.coursId,
    required this.titre,
    required this.consigne,
    this.fichierConsigne,
    required this.deadline,
    required this.typeNote,
  });

  factory DevoirModel.fromMap(Map<String, dynamic> map, String docId) {
    return DevoirModel(
      id: docId,
      matiereId: map['matiereId'] ?? '',
      coursId: map['coursId'] ?? '',
      titre: map['titre'] ?? '',
      consigne: map['consigne'] ?? '',
      fichierConsigne: map['fichierConsigne'],
      deadline: (map['deadline'] as Timestamp).toDate(),
      typeNote: map['typeNote'] ?? 'examen',
    );
  }

  Map<String, dynamic> toMap() => {
        'matiereId': matiereId,
        'coursId': coursId,
        'titre': titre,
        'consigne': consigne,
        if (fichierConsigne != null) 'fichierConsigne': fichierConsigne,
        'deadline': Timestamp.fromDate(deadline),
        'typeNote': typeNote,
      };
}
