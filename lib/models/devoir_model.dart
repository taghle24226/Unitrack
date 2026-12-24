import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

/// Critère de correction, avec son nombre de points.
class Critere {
  final String nom;
  final double sur;
  const Critere(this.nom, this.sur);
}

/// Question d'un QCM. La bonne réponse n'est connue que du serveur.
class QuestionQcm {
  final String enonce;
  final List<String> choix;
  const QuestionQcm(this.enonce, this.choix);
}

class DevoirModel {
  final String id;
  final String matiereId;
  final String coursId;
  final String titre;
  final String consigne;
  final String? fichierConsigne;
  final DateTime deadline;
  final String typeNote;
  final String enseignantId;
  final String promoId;

  /// Classe destinataire, vide pour toute la promotion.
  final String classeId;
  final DateTime? createdAt;
  final String chapitre;
  final List<Critere> criteres;
  final List<QuestionQcm> questions;

  bool get qcm => questions.isNotEmpty;

  const DevoirModel({
    required this.id,
    required this.matiereId,
    required this.coursId,
    required this.titre,
    required this.consigne,
    this.fichierConsigne,
    required this.deadline,
    required this.typeNote,
    this.enseignantId = '',
    this.promoId = '',
    this.classeId = '',
    this.createdAt,
    this.chapitre = '',
    this.criteres = const [],
    this.questions = const [],
  });

  factory DevoirModel.fromMap(Map<String, dynamic> map, String docId) {
    return DevoirModel(
      id: docId,
      matiereId: map['matiereId'] ?? '',
      coursId: map['coursId'] ?? '',
      titre: map['titre'] ?? '',
      consigne: map['consigne'] ?? '',
      fichierConsigne: map['fichierConsigne'],
      deadline: lireDate(map['deadline']) ?? dateInconnue,
      typeNote: map['typeNote'] ?? 'examen',
      enseignantId: map['enseignantId'] ?? '',
      promoId: map['promoId'] ?? '',
      classeId: map['classeId'] ?? '',
      createdAt: lireDate(map['createdAt']),
      chapitre: map['chapitre'] ?? '',
      criteres: [
        for (final c in lireMaps(map['criteres']))
          if ((lireDouble(c['sur']) ?? 0) > 0)
            Critere('${c['nom'] ?? ''}', lireDouble(c['sur'])!),
      ],
      questions: [
        for (final q in lireMaps(map['questions']))
          QuestionQcm('${q['enonce'] ?? ''}', lireTextes(q['choix'])),
      ],
    );
  }

  Map<String, dynamic> toMap() => {
        'matiereId': matiereId,
        'coursId': coursId,
        'titre': titre,
        'consigne': consigne,
        if (fichierConsigne != null) 'fichierConsigne': fichierConsigne,
        'deadline': Timestamp.fromDate(deadline),
        'typeNote': typeNote,
        'enseignantId': enseignantId,
        'promoId': promoId,
        'classeId': classeId,
        if (chapitre.isNotEmpty) 'chapitre': chapitre,
        if (criteres.isNotEmpty)
          'criteres': [
            for (final c in criteres) {'nom': c.nom, 'sur': c.sur},
          ],
        'cible': classeId.isEmpty ? promoId : 'classe_$classeId',
        if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
      };
}
