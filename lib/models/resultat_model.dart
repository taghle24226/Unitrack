import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

class ResultatModel {
  final String id;
  final String etudiantId;
  final String semestre;
  final String anneeUniv;
  final double moyenneGenerale;
  final String mention;
  final String statut;
  final bool publie;
  final bool verrouille;
  final DateTime? publieAt;

  /// Crédits acquis sur le semestre.
  final int credits;

  /// Détail par matière figé à la publication : le bulletin ne change pas si
  /// une note est modifiée ensuite.
  final List<Map<String, dynamic>> lignes;

  /// Rang de la publication : 1, puis +1 à chaque rectification. Les résultats
  /// antérieurs au versionnement n'ont pas ce champ et valent 1.
  final int version;

  /// Dossier de publication, vide pour un résultat antérieur au versionnement.
  final String publicationId;

  /// Seuils en vigueur à la publication, `null` s'ils n'ont pas été conservés.
  final double? seuilMatiere;
  final double? seuilSemestre;

  const ResultatModel({
    required this.id,
    required this.etudiantId,
    required this.semestre,
    required this.anneeUniv,
    required this.moyenneGenerale,
    required this.mention,
    required this.statut,
    required this.publie,
    required this.verrouille,
    this.publieAt,
    this.credits = 0,
    this.lignes = const [],
    this.version = 1,
    this.publicationId = '',
    this.seuilMatiere,
    this.seuilSemestre,
  });

  factory ResultatModel.fromMap(Map<String, dynamic> map, String docId) {
    return ResultatModel(
      id: docId,
      etudiantId: map['etudiantId'] ?? '',
      semestre: map['semestre'] ?? '',
      anneeUniv: map['anneeUniv'] ?? '',
      moyenneGenerale: lireDouble(map['moyenneGenerale']) ?? 0,
      mention: map['mention'] ?? 'Insuffisant',
      statut: map['statut'] ?? 'en_attente',
      publie: map['publie'] ?? false,
      verrouille: map['verrouille'] ?? false,
      publieAt: lireDate(map['publieAt']),
      credits: lireInt(map['credits']) ?? 0,
      lignes: lireMaps(map['lignes']),
      version: lireInt(map['version']) ?? 1,
      publicationId: map['publicationId'] ?? '',
      seuilMatiere: lireDouble(map['seuilMatiere']),
      seuilSemestre: lireDouble(map['seuilSemestre']),
    );
  }

  bool get rectifie => version > 1;

  /// Matière validée d'après le barème figé, `null` s'il n'est pas connu :
  /// on n'invente pas de décision pour un ancien bulletin.
  bool? matiereValidee(Map<String, dynamic> ligne) {
    if (ligne['validee'] is bool) return ligne['validee'] as bool;
    return null;
  }

  Map<String, dynamic> toMap() => {
        'etudiantId': etudiantId,
        'semestre': semestre,
        'anneeUniv': anneeUniv,
        'moyenneGenerale': moyenneGenerale,
        'mention': mention,
        'statut': statut,
        'publie': publie,
        'verrouille': verrouille,
        'credits': credits,
        'lignes': lignes,
        if (publicationId.isNotEmpty) 'publicationId': publicationId,
        if (publicationId.isNotEmpty) 'version': version,
        if (seuilMatiere != null) 'seuilMatiere': seuilMatiere,
        if (seuilSemestre != null) 'seuilSemestre': seuilSemestre,
        if (publieAt != null) 'publieAt': Timestamp.fromDate(publieAt!),
      };
}
