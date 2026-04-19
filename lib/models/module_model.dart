import 'package:flutter/material.dart';

class ModuleModel {
  final String id;
  final String nom;
  final String couleurHex;
  final String filiere;
  final String semestre;
  final int creditsTotal;
  final double? seuilOverride;

  const ModuleModel({
    required this.id,
    required this.nom,
    required this.couleurHex,
    required this.filiere,
    required this.semestre,
    required this.creditsTotal,
    this.seuilOverride,
  });

  Color get couleur => Color(
        int.parse('FF${couleurHex.replaceAll("#", "")}', radix: 16),
      );

  factory ModuleModel.fromMap(Map<String, dynamic> map, String docId) {
    return ModuleModel(
      id: docId,
      nom: map['nom'] ?? '',
      couleurHex: map['couleur'] ?? '#185FA5',
      filiere: map['filiere'] ?? '',
      semestre: map['semestre'] ?? '',
      creditsTotal: map['creditsTotal'] ?? 0,
      seuilOverride: map['seuilOverride']?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() => {
        'nom': nom,
        'couleur': couleurHex,
        'filiere': filiere,
        'semestre': semestre,
        'creditsTotal': creditsTotal,
        if (seuilOverride != null) 'seuilOverride': seuilOverride,
      };
}
