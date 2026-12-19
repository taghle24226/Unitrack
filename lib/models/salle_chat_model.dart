import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

enum TypeSalle { promo, matiere, groupeRevision }

class SalleChatModel {
  final String id;
  final String nom;
  final TypeSalle type;
  final String niveau;
  final String filiere;
  final List<String> membres;
  final List<String> accesNiveauxRequis;
  final DateTime? dernierMessageAt;
  final String? dernierMessage;
  final String? dernierAuteurId;

  const SalleChatModel({
    required this.id,
    required this.nom,
    required this.type,
    required this.niveau,
    required this.filiere,
    required this.membres,
    required this.accesNiveauxRequis,
    this.dernierMessageAt,
    this.dernierMessage,
    this.dernierAuteurId,
  });

  factory SalleChatModel.fromMap(Map<String, dynamic> map, String docId) {
    return SalleChatModel(
      id: docId,
      nom: map['nom'] ?? '',
      type: TypeSalle.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => TypeSalle.promo,
      ),
      niveau: map['niveau'] ?? '',
      filiere: map['filiere'] ?? '',
      membres: lireTextes(map['membres']),
      accesNiveauxRequis: lireTextes(map['accesNiveauxRequis']),
      dernierMessageAt: lireDate(map['dernierMessageAt']),
      dernierMessage: map['dernierMessage'],
      dernierAuteurId: map['dernierAuteurId'],
    );
  }

  Map<String, dynamic> toMap() => {
        'nom': nom,
        'type': type.name,
        'niveau': niveau,
        'filiere': filiere,
        'membres': membres,
        'accesNiveauxRequis': accesNiveauxRequis,
        if (dernierMessageAt != null)
          'dernierMessageAt': Timestamp.fromDate(dernierMessageAt!),
      };
}
