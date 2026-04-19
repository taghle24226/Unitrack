enum StatutMatiere { active, archivee }

enum RaisonArchivage { validee, manuelle }

class MatiereModel {
  final String id;
  final String moduleId;
  final String enseignantId;
  final String nom;
  final int credits;
  final int coefficient;
  final bool aTP;
  final StatutMatiere statut;
  final RaisonArchivage? archiveeRaison;
  final Map<String, dynamic>? formulaOverride;

  const MatiereModel({
    required this.id,
    required this.moduleId,
    required this.enseignantId,
    required this.nom,
    required this.credits,
    required this.coefficient,
    required this.aTP,
    required this.statut,
    this.archiveeRaison,
    this.formulaOverride,
  });

  bool get estActive => statut == StatutMatiere.active;

  factory MatiereModel.fromMap(Map<String, dynamic> map, String docId) {
    return MatiereModel(
      id: docId,
      moduleId: map['moduleId'] ?? '',
      enseignantId: map['enseignantId'] ?? '',
      nom: map['nom'] ?? '',
      credits: map['credits'] ?? 0,
      coefficient: map['coefficient'] ?? 1,
      aTP: map['aTP'] ?? false,
      statut: StatutMatiere.values.firstWhere(
        (s) => s.name == map['statut'],
        orElse: () => StatutMatiere.active,
      ),
      archiveeRaison: map['archiveeRaison'] != null
          ? RaisonArchivage.values.firstWhere(
              (r) => r.name == map['archiveeRaison'],
              orElse: () => RaisonArchivage.manuelle,
            )
          : null,
      formulaOverride: map['formulaOverride'],
    );
  }

  Map<String, dynamic> toMap() => {
        'moduleId': moduleId,
        'enseignantId': enseignantId,
        'nom': nom,
        'credits': credits,
        'coefficient': coefficient,
        'aTP': aTP,
        'statut': statut.name,
        if (archiveeRaison != null) 'archiveeRaison': archiveeRaison!.name,
        if (formulaOverride != null) 'formulaOverride': formulaOverride,
      };
}
