import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

enum StatutCours { brouillon, publie }

class CoursModel {
  final String id;
  final String matiereId;
  final String enseignantId;
  final String titre;
  final String contenu;
  final List<String> fichiers;
  final StatutCours statut;
  final DateTime createdAt;

  const CoursModel({
    required this.id,
    required this.matiereId,
    required this.enseignantId,
    required this.titre,
    required this.contenu,
    required this.fichiers,
    required this.statut,
    required this.createdAt,
  });

  factory CoursModel.fromMap(Map<String, dynamic> map, String docId) {
    return CoursModel(
      id: docId,
      matiereId: map['matiereId'] ?? '',
      enseignantId: map['enseignantId'] ?? '',
      titre: map['titre'] ?? '',
      contenu: map['contenu'] ?? '',
      fichiers: lireTextes(map['fichiers']),
      statut: StatutCours.values.firstWhere(
        (s) => s.name == map['statut'],
        orElse: () => StatutCours.brouillon,
      ),
      createdAt: lireDate(map['createdAt']) ?? dateInconnue,
    );
  }

  Map<String, dynamic> toMap() => {
        'matiereId': matiereId,
        'enseignantId': enseignantId,
        'titre': titre,
        'contenu': contenu,
        'fichiers': fichiers,
        'statut': statut.name,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}
