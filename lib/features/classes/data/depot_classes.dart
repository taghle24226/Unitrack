import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/depot.dart';
import '../../../core/listes/fil_pagine.dart';
import '../../../models/cours_model.dart';
import '../../../models/devoir_model.dart';
import '../../../models/fiche.dart';
import '../../../models/parse.dart';

/// Classes, supports de cours, annonces et commentaires.
mixin DepotClasses on Depot {
  // ── Cours ──────────────────────────────────────────────────────────────────

  Stream<List<CoursModel>> coursPublies(String matiereId) =>
      pourMoi(() => liste(
            col('cours')
                .where('matiereId', isEqualTo: matiereId)
                .where('statut', isEqualTo: StatutCours.publie.name)
                .where('cible', whereIn: cibles),
            CoursModel.fromMap,
          ).map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt))));

  Stream<List<CoursModel>> coursEnseignant(String uid) => liste(
          col('cours').where('enseignantId', isEqualTo: uid),
          CoursModel.fromMap)
      .map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Future<void> creerCours(CoursModel cours) => col('cours').add(cours.toMap());

  Future<void> publierCours(String id) =>
      col('cours').doc(id).update({'statut': StatutCours.publie.name});

  /// Contenus adressés à une classe. Seuls les cours publiés : un brouillon
  /// n'est lu que par son auteur.
  Stream<List<CoursModel>> coursClasse(String classeId) => liste(
          col('cours')
              .where('cible', isEqualTo: 'classe_$classeId')
              .where('statut', isEqualTo: StatutCours.publie.name),
          CoursModel.fromMap)
      .map((l) => l..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  Stream<List<DevoirModel>> devoirsClasse(String classeId) => liste(
          col('devoirs').where('cible', isEqualTo: 'classe_$classeId'),
          DevoirModel.fromMap)
      .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline)));

  // ── Classes ────────────────────────────────────────────────────────────────

  /// Classes d'un enseignant, ou toutes pour qui les gère.
  /// Classes d'un enseignant. La scolarité, elle, lit la liste page par page.
  Stream<List<Fiche>> classesDe(String enseignant) => liste(
      col('classes').where('enseignants', arrayContains: enseignant),
      (m, id) => Fiche(id, m)).map((l) => l
    ..sort((a, b) =>
        a.texte('nom').toLowerCase().compareTo(b.texte('nom').toLowerCase())));

  CollectionReference<Map<String, dynamic>> _annonces(String classeId) =>
      col('classes').doc(classeId).collection('annonces');

  /// [jusqua] : un étudiant ne lit que ce qui est déjà publié. Les règles
  /// exigent que la requête le dise.
  Stream<List<Fiche>> annonces(String classeId, {DateTime? jusqua}) {
    Query<Map<String, dynamic>> q = _annonces(classeId);
    if (jusqua != null) {
      q = q.where('publieLe', isLessThanOrEqualTo: Timestamp.fromDate(jusqua));
    }
    return liste(q.orderBy('publieLe', descending: true).limit(200),
        (m, id) => Fiche(id, m));
  }

  Future<void> publierAnnonce(String classeId,
          {required String texte,
          required String auteurId,
          required String auteurNom,
          required DateTime? publieLe,
          required bool commentaires,
          required bool epingle}) =>
      _annonces(classeId).add({
        'texte': texte,
        'auteurId': auteurId,
        'auteurNom': auteurNom,
        'publieLe': publieLe == null
            ? FieldValue.serverTimestamp()
            : Timestamp.fromDate(publieLe),
        'commentaires': commentaires,
        'epingle': epingle,
        'creeLe': FieldValue.serverTimestamp(),
      });

  Future<void> modifierAnnonce(
          String classeId, String id, Map<String, Object?> champs) =>
      _annonces(classeId).doc(id).update(champs);

  Future<void> retirerAnnonce(String classeId, String id) =>
      _annonces(classeId).doc(id).delete();

  /// [moderation] : l'enseignant voit aussi les commentaires masqués.
  FilPagine commentaires(String classeId, String annonceId,
      {required bool moderation}) {
    Query<Map<String, dynamic>> q =
        _annonces(classeId).doc(annonceId).collection('commentaires');
    if (!moderation) q = q.where('masque', isEqualTo: false);
    return FilPagine(q);
  }

  Future<void> commenter(String classeId, String annonceId,
          {required String texte,
          required String auteurId,
          required String auteurNom}) =>
      _annonces(classeId).doc(annonceId).collection('commentaires').add({
        'texte': texte,
        'auteurId': auteurId,
        'auteurNom': auteurNom,
        'le': FieldValue.serverTimestamp(),
        'masque': false,
      });

  Future<void> masquerCommentaire(
          String classeId, String annonceId, String id, bool masque) =>
      _annonces(classeId)
          .doc(annonceId)
          .collection('commentaires')
          .doc(id)
          .update({'masque': masque});

  Stream<List<Fiche>> participants(String classeId) => liste(
      col('classes').doc(classeId).collection('participants'),
      (m, id) => Fiche(id, m)).map((l) => l
    ..sort((a, b) =>
        a.texte('nom').toLowerCase().compareTo(b.texte('nom').toLowerCase())));

  /// Cours mis en favori, dans l'espace privé du membre.
  DocumentReference<Map<String, dynamic>> _favoris(String uid) =>
      col('members').doc(uid).collection('prive').doc('favoris');

  Stream<Set<String>> favoris(String uid) =>
      _favoris(uid).snapshots().map((d) => {...lireTextes(d.data()?['cours'])});

  Future<void> definirFavori(String uid, String coursId, bool favori) =>
      _favoris(uid).set({
        'cours': favori
            ? FieldValue.arrayUnion([coursId])
            : FieldValue.arrayRemove([coursId]),
      }, SetOptions(merge: true));
}
