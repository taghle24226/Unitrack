import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String salleId;
  final String auteurId;
  final String? texte;
  final Map<String, dynamic>? fichier;
  final String? edtRef;
  final bool epingle;
  final DateTime envoieAt;

  const MessageModel({
    required this.id,
    required this.salleId,
    required this.auteurId,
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
      texte: map['texte'],
      fichier: map['fichier'],
      edtRef: map['edtRef'],
      epingle: map['epingle'] ?? false,
      envoieAt: (map['envoieAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'salleId': salleId,
        'auteurId': auteurId,
        if (texte != null) 'texte': texte,
        if (fichier != null) 'fichier': fichier,
        if (edtRef != null) 'edtRef': edtRef,
        'epingle': epingle,
        'envoieAt': Timestamp.fromDate(envoieAt),
      };
}
