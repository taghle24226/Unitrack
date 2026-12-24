import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

enum StatutCours { brouillon, publie }

class CoursModel {
  final String id;
  final String matiereId;
  final String enseignantId;

  /// Destinataires : une promotion, ou `classe_{id}`.
  final String cible;
  final String classeId;
  final String titre;
  final String contenu;
  final List<String> fichiers;

  /// Regroupe les supports et devoirs d'une classe.
  final String chapitre;
  final List<String> liens;
  final StatutCours statut;
  final DateTime createdAt;

  const CoursModel({
    required this.id,
    required this.matiereId,
    required this.enseignantId,
    this.cible = '',
    this.classeId = '',
    required this.titre,
    required this.contenu,
    required this.fichiers,
    this.chapitre = '',
    this.liens = const [],
    required this.statut,
    required this.createdAt,
  });

  factory CoursModel.fromMap(Map<String, dynamic> map, String docId) {
    return CoursModel(
      id: docId,
      matiereId: map['matiereId'] ?? '',
      enseignantId: map['enseignantId'] ?? '',
      cible: map['cible'] ?? '',
      classeId: map['classeId'] ?? '',
      titre: map['titre'] ?? '',
      contenu: map['contenu'] ?? '',
      fichiers: lireTextes(map['fichiers']),
      chapitre: map['chapitre'] ?? '',
      liens: lireTextes(map['liens']),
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
        'cible': cible,
        'classeId': classeId,
        'titre': titre,
        'contenu': contenu,
        'fichiers': fichiers,
        if (chapitre.isNotEmpty) 'chapitre': chapitre,
        if (liens.isNotEmpty) 'liens': liens,
        'statut': statut.name,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}
