import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../models/fiche.dart';

/// Issue d'une écriture : confirmée par le serveur, ou gardée sur l'appareil
/// en attendant le retour du réseau.
enum Ecriture { confirmee, enAttente }

/// Hors connexion, Firestore conserve l'écriture mais son `Future` ne se
/// termine jamais. Sans délai, l'interface resterait bloquée sur un chargement.
Future<Ecriture> ecrire(
  Future<void> operation, {
  Duration delai = const Duration(seconds: 6),
}) async {
  try {
    await operation.timeout(delai);
    return Ecriture.confirmee;
  } on TimeoutException {
    return Ecriture.enAttente;
  }
}

/// Socle des dépôts : l'établissement ouvert et ce que les règles exigent de
/// chaque requête. Les dépôts d'un domaine s'y ajoutent.
abstract class Depot {
  final FirebaseFirestore db;
  final FirebaseStorage Function() storage;

  /// Établissement ouvert. Chaque lecture et chaque écriture passe par lui :
  /// un envoi gardé hors connexion garde donc son établissement d'origine.
  final String institutionId;

  /// Promotion et classes du membre, exigées par les règles dans les requêtes.
  final List<String> cibles;

  /// Campus d'une délégation limitée.
  final List<String> campus;

  Depot(this.db, this.storage,
      {required this.institutionId,
      this.cibles = const [],
      this.campus = const []});

  CollectionReference<Map<String, dynamic>> col(String nom) {
    if (institutionId.isEmpty) throw StateError('Aucun établissement ouvert');
    return db.collection('institutions/$institutionId/$nom');
  }

  /// Une délégation limitée à des campus ne peut lire que les siens.
  Query<Map<String, dynamic>> dansCampus(Query<Map<String, dynamic>> q) =>
      campus.isEmpty ? q : q.where('campusId', whereIn: campus);

  Stream<List<T>> liste<T>(
    Query<Map<String, dynamic>> requete,
    T Function(Map<String, dynamic>, String) lire,
  ) =>
      requete.snapshots().map(
            (s) => [for (final d in s.docs) lire(d.data(), d.id)],
          );

  /// Une requête « l'une de ces valeurs » doit en avoir au moins une.
  Stream<List<T>> pourMoi<T>(Stream<List<T>> Function() lire) =>
      cibles.isEmpty ? Stream.value(<T>[]) : lire();

  /// Un document de l'établissement, désigné par son chemin.
  Stream<Fiche?> dossier(String chemin) => col(chemin.split('/').first)
      .firestore
      .doc('institutions/$institutionId/$chemin')
      .snapshots()
      .map((d) => d.data() == null ? null : Fiche(d.id, d.data()!));
}
