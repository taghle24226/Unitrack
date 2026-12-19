import 'parse.dart';

class ConfigCalculModel {
  final String filiere;
  final String semestre;
  final double poidsTD;
  final double poidsTP;
  final double poidsExam;
  final double poidsTDsansTP;
  final double poidsExamSansTP;
  final double seuilMatiere;
  final double seuilModule;
  final double seuilSemestre;
  final int creditsMinSemestre;
  final double tauxAbsenceMax;
  final Map<String, dynamic> mentions;

  const ConfigCalculModel({
    required this.filiere,
    required this.semestre,
    required this.poidsTD,
    required this.poidsTP,
    required this.poidsExam,
    required this.poidsTDsansTP,
    required this.poidsExamSansTP,
    required this.seuilMatiere,
    required this.seuilModule,
    required this.seuilSemestre,
    required this.creditsMinSemestre,
    required this.tauxAbsenceMax,
    required this.mentions,
  });

  /// Barème appliqué tant que la scolarité n'a rien enregistré.
  factory ConfigCalculModel.parDefaut() => ConfigCalculModel.fromMap(const {});

  factory ConfigCalculModel.fromMap(Map<String, dynamic> map) {
    return ConfigCalculModel(
      filiere: map['filiere'] ?? '',
      semestre: map['semestre'] ?? '',
      poidsTD: lireDouble(map['poidsTD']) ?? 0.3,
      poidsTP: lireDouble(map['poidsTP']) ?? 0.2,
      poidsExam: lireDouble(map['poidsExam']) ?? 0.5,
      poidsTDsansTP: lireDouble(map['poidsTDsansTP']) ?? 0.4,
      poidsExamSansTP: lireDouble(map['poidsExamSansTP']) ?? 0.6,
      seuilMatiere: lireDouble(map['seuilMatiere']) ?? 8.0,
      seuilModule: lireDouble(map['seuilModule']) ?? 10.0,
      seuilSemestre: lireDouble(map['seuilSemestre']) ?? 10.0,
      creditsMinSemestre: lireInt(map['creditsMinSemestre']) ?? 12,
      tauxAbsenceMax: lireDouble(map['tauxAbsenceMax']) ?? 25.0,
      mentions: map['mentions'] is Map
          ? Map<String, dynamic>.from(map['mentions'])
          : const {
              'tb': 16,
              'bien': 14,
              'ab': 12,
              'passable': 10,
            },
    );
  }

  Map<String, dynamic> toMap() => {
        'filiere': filiere,
        'semestre': semestre,
        'poidsTD': poidsTD,
        'poidsTP': poidsTP,
        'poidsExam': poidsExam,
        'poidsTDsansTP': poidsTDsansTP,
        'poidsExamSansTP': poidsExamSansTP,
        'seuilMatiere': seuilMatiere,
        'seuilModule': seuilModule,
        'seuilSemestre': seuilSemestre,
        'creditsMinSemestre': creditsMinSemestre,
        'tauxAbsenceMax': tauxAbsenceMax,
        'mentions': mentions,
      };
}
