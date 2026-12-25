import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/depot.dart';
import '../../../models/message_model.dart';
import '../../../models/parse.dart';
import '../../../models/promo.dart';
import '../../../models/salle_chat_model.dart';

/// Salles, messages et état de lecture partagé entre les appareils.
mixin DepotMessagerie on Depot {
  // ── Messagerie ─────────────────────────────────────────────────────────────

  Stream<List<SalleChatModel>> salles(Promo promo) => liste(
        col('salles')
            .where('filiere', isEqualTo: promo.filiere)
            .where('niveau', isEqualTo: promo.niveau),
        SalleChatModel.fromMap,
      );

  /// Crée la salle à sa première ouverture. Sans effet si elle existe déjà.
  Future<void> ouvrirSalle(SalleChatModel salle) async {
    final ref = col('salles').doc(salle.id);
    if (!(await ref.get()).exists) await ref.set(salle.toMap());
  }

  Future<void> creerGroupe(String nom, Promo promo, String uid) =>
      col('salles').add(
        SalleChatModel(
          id: '',
          nom: nom,
          type: TypeSalle.groupeRevision,
          niveau: promo.niveau,
          filiere: promo.filiere,
          membres: [uid],
          accesNiveauxRequis: const [],
        ).toMap(),
      );

  Stream<List<MessageModel>> messages(String salleId) => liste(
        col('salles')
            .doc(salleId)
            .collection('messages')
            .orderBy('envoieAt', descending: true)
            .limit(200),
        MessageModel.fromMap,
      );

  Future<void> envoyerMessage(MessageModel message) {
    final salle = col('salles').doc(message.salleId);
    final lot = db.batch()
      ..set(salle.collection('messages').doc(), message.toMap())
      ..update(salle, {
        'dernierMessage':
            message.texte ?? '📎 ${message.fichier?['nom'] ?? 'Fichier'}',
        'dernierMessageAt': Timestamp.fromDate(message.envoieAt),
        'dernierAuteurId': message.auteurId,
      });
    return lot.commit();
  }

  // ── État de lecture, partagé entre les appareils ───────────────────────────

  DocumentReference<Map<String, dynamic>> prive(String uid, String doc) =>
      col('members').doc(uid).collection('prive').doc(doc);

  Stream<Set<String>> notificationsLues(String uid) =>
      prive(uid, 'notifications')
          .snapshots()
          .map((d) => lireTextes(d.data()?['lues']).toSet());

  Future<void> marquerLues(String uid, Iterable<String> ids) =>
      prive(uid, 'notifications').set(
        {'lues': FieldValue.arrayUnion(ids.toList())},
        SetOptions(merge: true),
      );

  Stream<Map<String, DateTime>> sallesLues(String uid) =>
      prive(uid, 'salles').snapshots().map((d) => {
            for (final e in (d.data() ?? const {}).entries)
              e.key: lireDate(e.value) ?? dateInconnue,
          });

  Future<void> marquerSalleLue(String uid, String salleId) =>
      prive(uid, 'salles')
          .set({salleId: Timestamp.now()}, SetOptions(merge: true));
}
