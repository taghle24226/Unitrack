class ProgressionModel {
  final String etudiantId;
  final String niveauActuel;
  final List<String> niveauxValides;
  final List<String> accesNiveaux;
  final List<String> matieresRattrapage;
  final DateTime updatedAt;

  const ProgressionModel({
    required this.etudiantId,
    required this.niveauActuel,
    required this.niveauxValides,
    required this.accesNiveaux,
    required this.matieresRattrapage,
    required this.updatedAt,
  });

  factory ProgressionModel.fromMap(Map<String, dynamic> map) {
    return ProgressionModel(
      etudiantId: map['etudiantId'] ?? '',
      niveauActuel: map['niveauActuel'] ?? 'L1',
      niveauxValides: List<String>.from(map['niveauxValides'] ?? []),
      accesNiveaux: List<String>.from(map['accesNiveaux'] ?? []),
      matieresRattrapage: List<String>.from(map['matieresRattrapage'] ?? []),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'niveauActuel': niveauActuel,
        'niveauxValides': niveauxValides,
        'accesNiveaux': accesNiveaux,
        'matieresRattrapage': matieresRattrapage,
        'updatedAt': updatedAt.toIso8601String(),
      };
}
