import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final _db = FirebaseFirestore.instance;

  // Lire un document
  Future<Map<String, dynamic>?> getDoc(String collection, String id) async {
    final doc = await _db.collection(collection).doc(id).get();
    return doc.exists ? doc.data() : null;
  }

  // Stream d'une collection avec filtre optionnel
  Stream<QuerySnapshot> streamCollection(
    String collection, {
    String? whereField,
    Object? whereValue,
    String? orderBy,
    bool descending = false,
  }) {
    Query q = _db.collection(collection);
    if (whereField != null && whereValue != null) {
      q = q.where(whereField, isEqualTo: whereValue);
    }
    if (orderBy != null) q = q.orderBy(orderBy, descending: descending);
    return q.snapshots();
  }

  // Créer un document avec ID auto
  Future<String> addDoc(String collection, Map<String, dynamic> data) async {
    final ref = await _db.collection(collection).add(data);
    return ref.id;
  }

  // Créer ou mettre à jour un document avec ID connu
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) =>
      _db.collection(collection).doc(id).set(data, SetOptions(merge: true));

  // Mettre à jour des champs spécifiques
  Future<void> updateDoc(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) =>
      _db.collection(collection).doc(id).update(data);

  // Supprimer un document
  Future<void> deleteDoc(String collection, String id) =>
      _db.collection(collection).doc(id).delete();

  // Stream d'un seul document
  Stream<DocumentSnapshot> streamDoc(String collection, String id) =>
      _db.collection(collection).doc(id).snapshots();
}
