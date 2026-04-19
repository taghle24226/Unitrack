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

  factory ConfigCalculModel.fromMap(Map<String, dynamic> map) {
    return ConfigCalculModel(
      filiere: map['filiere'] ?? '',
      semestre: map['semestre'] ?? '',
      poidsTD: (map['poidsTD'] ?? 0.0).toDouble(),
      poidsTP: (map['poidsTP'] ?? 0.0).toDouble(),
      poidsExam: (map['poidsExam'] ?? 0.6).toDouble(),
      poidsTDsansTP: (map['poidsTDsansTP'] ?? 0.4).toDouble(),
      poidsExamSansTP: (map['poidsExamSansTP'] ?? 0.6).toDouble(),
      seuilMatiere: (map['seuilMatiere'] ?? 10.0).toDouble(),
      seuilModule: (map['seuilModule'] ?? 10.0).toDouble(),
      seuilSemestre: (map['seuilSemestre'] ?? 10.0).toDouble(),
      creditsMinSemestre: map['creditsMinSemestre'] ?? 12,
      tauxAbsenceMax: (map['tauxAbsenceMax'] ?? 25.0).toDouble(),
      mentions: map['mentions'] ?? {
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
