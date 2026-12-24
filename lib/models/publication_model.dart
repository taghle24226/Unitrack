import 'parse.dart';

enum EtatPublication {
  /// Résultats en cours de dépôt : rien n'est visible des étudiants.
  preparation,

  /// Version complète, vérifiée et visible.
  finale,
}

/// Dossier de publication d'une promotion pour un semestre.
///
/// [version] est la version en cours ; [versionFinale] la dernière version
/// complète, celle que voient les étudiants (0 s'il n'y en a pas).
class PublicationModel {
  final String id;
  final String anneeUniv;
  final String semestre;
  final String promoId;
  final int version;
  final int versionFinale;
  final EtatPublication etat;
  final int total;
  final String jeton;
  final String auteurId;
  final String auteurNom;
  final String motif;
  final DateTime? debutAt;
  final DateTime? valideeAt;

  const PublicationModel({
    required this.id,
    required this.anneeUniv,
    required this.semestre,
    required this.promoId,
    required this.version,
    required this.versionFinale,
    required this.etat,
    required this.total,
    required this.jeton,
    required this.auteurId,
    required this.auteurNom,
    this.motif = '',
    this.debutAt,
    this.valideeAt,
  });

  static String idPour(String annee, String semestre, String promoId) =>
      '${annee}_${semestre}_$promoId';

  bool get interrompue => etat == EtatPublication.preparation;

  factory PublicationModel.fromMap(Map<String, dynamic> map, String docId) =>
      PublicationModel(
        id: docId,
        anneeUniv: map['anneeUniv'] ?? '',
        semestre: map['semestre'] ?? '',
        promoId: map['promoId'] ?? '',
        version: lireInt(map['version']) ?? 1,
        versionFinale: lireInt(map['versionFinale']) ?? 0,
        etat: map['etat'] == EtatPublication.finale.name
            ? EtatPublication.finale
            : EtatPublication.preparation,
        total: lireInt(map['total']) ?? 0,
        jeton: map['jeton'] ?? '',
        auteurId: map['auteurId'] ?? '',
        auteurNom: map['auteurNom'] ?? '',
        motif: map['motif'] ?? '',
        debutAt: lireDate(map['debutAt']),
        valideeAt: lireDate(map['valideeAt']),
      );
}

/// Une version conservée dans l'historique, jamais modifiée après validation.
class VersionPublication {
  final int version;
  final EtatPublication etat;
  final int total;
  final String auteurNom;
  final String motif;
  final DateTime? date;

  /// Reprise d'une publication faite avant le versionnement.
  final bool anterieure;

  const VersionPublication({
    required this.version,
    required this.etat,
    required this.total,
    required this.auteurNom,
    required this.motif,
    required this.date,
    required this.anterieure,
  });

  factory VersionPublication.fromMap(Map<String, dynamic> map, String docId) =>
      VersionPublication(
        version: int.tryParse(docId) ?? 0,
        etat: map['etat'] == EtatPublication.finale.name
            ? EtatPublication.finale
            : EtatPublication.preparation,
        total: lireInt(map['total']) ?? 0,
        auteurNom: map['auteurNom'] ?? '',
        motif: map['motif'] ?? '',
        date: lireDate(map['valideeAt']) ?? lireDate(map['debutAt']),
        anterieure: map['origine'] == 'anterieure',
      );
}
