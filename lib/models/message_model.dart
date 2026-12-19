import 'package:cloud_firestore/cloud_firestore.dart';

import 'parse.dart';

class MessageModel {
  final String id;
  final String salleId;
  final String auteurId;
  final String auteurNom;
  final String? texte;
  final Map<String, dynamic>? fichier;
  final String? edtRef;
  final bool epingle;
  final DateTime envoieAt;

  const MessageModel({
    required this.id,
    required this.salleId,
    required this.auteurId,
    this.auteurNom = '',
    this.texte,
    this.fichier,
    this.edtRef,
    required this.epingle,
    required this.envoieAt,
  });

  factory MessageModel.fromMap(Map<String, dynamic> map, String docId) {
    return MessageModel(
      id: docId,
      salleId: map['salleId'] ?? '',
      auteurId: map['auteurId'] ?? '',
      auteurNom: map['auteurNom'] ?? '',
      texte: map['texte'],
      fichier: map['fichier'] is Map
          ? Map<String, dynamic>.from(map['fichier'])
          : null,
      edtRef: map['edtRef'],
      epingle: map['epingle'] ?? false,
      envoieAt: lireDate(map['envoieAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'salleId': salleId,
        'auteurId': auteurId,
        'auteurNom': auteurNom,
        if (texte != null) 'texte': texte,
        if (fichier != null) 'fichier': fichier,
        if (edtRef != null) 'edtRef': edtRef,
        'epingle': epingle,
        'envoieAt': Timestamp.fromDate(envoieAt),
      };
}
