import 'parse.dart';

enum StatutMatiere { active, archivee }

enum RaisonArchivage { validee, manuelle }

class MatiereModel {
  final String id;
  final String moduleId;
  final String enseignantId;
  final String nom;
  final String enseignantNom;

  /// Promotion (« RSS_L2 ») et semestre (« S1 ») recopiés depuis le module pour
  /// que l'étudiant charge ses matières en une seule requête.
  final String promoId;
  final String semestre;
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
    this.enseignantNom = '',
    this.promoId = '',
    this.semestre = '',
    required this.credits,
    required this.coefficient,
    required this.aTP,
    required this.statut,
    this.archiveeRaison,
    this.formulaOverride,
  });

  /// Abréviation affichée dans les pastilles (« Algorithmique » → « ALG »).
  String get code {
    final lettres = nom.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ0-9]'), '');
    return lettres
        .substring(0, lettres.length < 3 ? lettres.length : 3)
        .toUpperCase();
  }

  bool get estActive => statut == StatutMatiere.active;

  factory MatiereModel.fromMap(Map<String, dynamic> map, String docId) {
    return MatiereModel(
      id: docId,
      moduleId: map['moduleId'] ?? '',
      enseignantId: map['enseignantId'] ?? '',
      nom: map['nom'] ?? '',
      enseignantNom: map['enseignantNom'] ?? '',
      promoId: map['promoId'] ?? '',
      semestre: map['semestre'] ?? '',
      credits: lireInt(map['credits']) ?? 0,
      coefficient: lireInt(map['coefficient']) ?? 1,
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
      formulaOverride: map['formulaOverride'] is Map
          ? Map<String, dynamic>.from(map['formulaOverride'])
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
        'moduleId': moduleId,
        'enseignantId': enseignantId,
        'nom': nom,
        'enseignantNom': enseignantNom,
        'promoId': promoId,
        'semestre': semestre,
        'credits': credits,
        'coefficient': coefficient,
        'aTP': aTP,
        'statut': statut.name,
        if (archiveeRaison != null) 'archiveeRaison': archiveeRaison!.name,
        if (formulaOverride != null) 'formulaOverride': formulaOverride,
      };
}
