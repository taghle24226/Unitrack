import 'package:flutter/material.dart';

import 'parse.dart';

class ModuleModel {
  final String id;
  final String nom;
  final String couleurHex;
  final String filiere;
  final String semestre;

  /// Niveau (L1…M2). Absent des anciens documents : chaîne vide.
  final String niveau;
  final int creditsTotal;
  final double? seuilOverride;

  const ModuleModel({
    required this.id,
    required this.nom,
    required this.couleurHex,
    required this.filiere,
    required this.semestre,
    this.niveau = '',
    required this.creditsTotal,
    this.seuilOverride,
  });

  Color get couleur => Color(
        int.tryParse('FF${couleurHex.replaceAll("#", "")}', radix: 16) ??
            0xFF185FA5,
      );

  factory ModuleModel.fromMap(Map<String, dynamic> map, String docId) {
    return ModuleModel(
      id: docId,
      nom: map['nom'] ?? '',
      couleurHex: map['couleur'] ?? '#185FA5',
      filiere: map['filiere'] ?? '',
      semestre: map['semestre'] ?? '',
      niveau: map['niveau'] ?? '',
      creditsTotal: lireInt(map['creditsTotal']) ?? 0,
      seuilOverride: lireDouble(map['seuilOverride']),
    );
  }

  Map<String, dynamic> toMap() => {
        'nom': nom,
        'couleur': couleurHex,
        'filiere': filiere,
        'semestre': semestre,
        'niveau': niveau,
        'creditsTotal': creditsTotal,
        if (seuilOverride != null) 'seuilOverride': seuilOverride,
      };
}
