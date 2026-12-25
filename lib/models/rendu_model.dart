import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

enum StatutRendu {
  enCours,
  rendu,
  corrige,

  /// Retourné par l'enseignant : une nouvelle version est attendue.
  aReprendre
}

/// Où en est un dépôt vis-à-vis de l'échéance.
///
/// Convention : seule l'heure de réception par le serveur fait foi, et un rendu
/// reçu à l'instant exact de l'échéance est à l'heure. Le retard est une
/// information pour l'enseignant ; aucune pénalité n'est appliquée.
enum PonctualiteRendu {
  /// Gardé sur l'appareil : le serveur ne l'a pas encore reçu.
  enAttente,
  aLHeure,
  enRetard,

  /// Déposé par une ancienne version : l'heure vient de l'appareil et n'a pas
  /// été contrôlée par le serveur.
  nonVerifiee,
}

/// Où en est un travail, du point de vue de l'étudiant. Règle unique : un
/// écran choisit ses mots et ses couleurs, jamais le statut.
enum EtatTravail {
  aFaire,

  /// Rien n'a été déposé et l'échéance est passée.
  manquant,

  /// Retourné par l'enseignant : le dépôt précédent ne compte plus.
  aReprendre,

  /// Gardé sur l'appareil, pas encore reçu par le serveur.
  enAttente,
  envoye,

  /// Reçu après l'échéance.
  enRetard,
  corrige;

  /// Plus rien à faire pour l'étudiant.
  bool get fait => switch (this) {
        aFaire || manquant || aReprendre => false,
        enAttente || envoye || enRetard || corrige => true,
      };
}

EtatTravail etatTravail(
    RenduModel? rendu, DateTime echeance, DateTime maintenant) {
  switch (rendu?.statut) {
    case null || StatutRendu.enCours:
      return echeance.isBefore(maintenant)
          ? EtatTravail.manquant
          : EtatTravail.aFaire;
    case StatutRendu.aReprendre:
      return EtatTravail.aReprendre;
    case StatutRendu.corrige:
      return EtatTravail.corrige;
    case StatutRendu.rendu:
      return switch (rendu!.ponctualite(echeance)) {
        PonctualiteRendu.enAttente => EtatTravail.enAttente,
        PonctualiteRendu.enRetard => EtatTravail.enRetard,
        _ => EtatTravail.envoye,
      };
  }
}

class RenduModel {
  final String id;
  final String devoirId;
  final String etudiantId;
  final String? fichier;
  final String? texte;
  final StatutRendu statut;
  final double? note;
  final String? feedback;
  final DateTime? rendusAt;
  final DateTime? corrigeAt;

  /// Heure de l'appareil quand l'étudiant a appuyé sur « Soumettre ». Elle est
  /// indicative : l'horloge peut être décalée.
  final DateTime? deposeLocalAt;

  /// `true` si [rendusAt] a été fixé par le serveur, ce que garantissent les
  /// règles Firestore.
  final bool horodatageServeur;

  /// `true` tant que l'écriture n'a pas été confirmée par le serveur.
  final bool enAttente;

  /// Copies dénormalisées : elles évitent une lecture par rendu dans la liste
  /// de correction et servent aux règles de sécurité.
  final String enseignantId;
  final String matiereId;
  final String etudiantNom;
  final String devoirTitre;

  /// Points obtenus par critère, et réponses d'un QCM.
  final List<double> criteres;
  final List<int> reponses;

  const RenduModel({
    required this.id,
    required this.devoirId,
    required this.etudiantId,
    this.fichier,
    this.texte,
    required this.statut,
    this.note,
    this.feedback,
    this.rendusAt,
    this.corrigeAt,
    this.deposeLocalAt,
    this.horodatageServeur = false,
    this.enAttente = false,
    this.enseignantId = '',
    this.matiereId = '',
    this.etudiantNom = '',
    this.devoirTitre = '',
    this.criteres = const [],
    this.reponses = const [],
  });

  factory RenduModel.fromMap(Map<String, dynamic> map, String docId,
      {bool enAttente = false}) {
    return RenduModel(
      id: docId,
      devoirId: map['devoirId'] ?? '',
      etudiantId: map['etudiantId'] ?? '',
      fichier: map['fichier'],
      texte: map['texte'],
      statut: StatutRendu.values.firstWhere(
        (s) => s.name == map['statut'],
        orElse: () => StatutRendu.enCours,
      ),
      note: lireDouble(map['note']),
      feedback: map['feedback'],
      rendusAt: lireDate(map['rendusAt']),
      corrigeAt: lireDate(map['corrigeAt']),
      deposeLocalAt: lireDate(map['deposeLocalAt']),
      horodatageServeur: map['horodatage'] == 'serveur',
      enAttente: enAttente,
      enseignantId: map['enseignantId'] ?? '',
      matiereId: map['matiereId'] ?? '',
      etudiantNom: map['etudiantNom'] ?? '',
      devoirTitre: map['devoirTitre'] ?? '',
      criteres: [
        for (final c
            in map['criteres'] is List ? map['criteres'] as List : const [])
          lireDouble(c) ?? 0,
      ],
      reponses: [
        for (final r
            in map['reponses'] is List ? map['reponses'] as List : const [])
          lireInt(r) ?? -1,
      ],
    );
  }

  PonctualiteRendu ponctualite(DateTime echeance) {
    // Un rendu déjà noté a forcément été reçu : une correction ou une
    // modification en cours d'envoi ne remet pas la réception en cause.
    if (rendusAt == null || (enAttente && statut != StatutRendu.corrige)) {
      return PonctualiteRendu.enAttente;
    }
    if (!horodatageServeur) return PonctualiteRendu.nonVerifiee;
    return rendusAt!.isAfter(echeance)
        ? PonctualiteRendu.enRetard
        : PonctualiteRendu.aLHeure;
  }

  Map<String, dynamic> toMap() => {
        'devoirId': devoirId,
        'etudiantId': etudiantId,
        if (fichier != null) 'fichier': fichier,
        if (texte != null) 'texte': texte,
        'statut': statut.name,
        if (note != null) 'note': note,
        if (feedback != null) 'feedback': feedback,
        if (rendusAt != null) 'rendusAt': Timestamp.fromDate(rendusAt!),
        if (corrigeAt != null) 'corrigeAt': Timestamp.fromDate(corrigeAt!),
        if (deposeLocalAt != null)
          'deposeLocalAt': Timestamp.fromDate(deposeLocalAt!),
        if (horodatageServeur) 'horodatage': 'serveur',
        'enseignantId': enseignantId,
        'matiereId': matiereId,
        'etudiantNom': etudiantNom,
        'devoirTitre': devoirTitre,
      };
}
