import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/listes/fil_pagine.dart';
import '../../../models/fiche.dart';

/// Listes d'UniTrack Connect. Chacune ne demande que ce que les règles
/// ouvrent à la personne connectée.
enum ListeReseau {
  offres,
  offresDomaine,
  mesDisponibilites,
  mesCandidatures,
  mesFils, //
  mesMissions,
  mesCvs,
  mesPartages,
  mesMarques,
  enseignants,
  favoris,
  offresEtablissement,
  filsEtablissement,
  candidaturesEtablissement,
  missionsEtablissement,
}

/// Une liste et ce qu'il en reste à lire : rien n'est coupé en silence.
typedef Tranche = ({List<Fiche> elements, bool encore});

/// Qui lit, et depuis où. [cles] : disciplines suivies, déjà étendues.
typedef Lecteur = ({
  String uid,
  String institution,
  List<String> campus,
  List<String> cles,
});

/// Lectures du réseau de recrutement. Toutes les écritures passent par le
/// serveur : cette classe n'en contient aucune.
class DepotReseau {
  final FirebaseFirestore _db;
  const DepotReseau(this._db);

  CollectionReference<Map<String, dynamic>> _c(String nom) =>
      _db.collection('reseau/v1/$nom');

  static Query<Map<String, dynamic>> _campus(
          Query<Map<String, dynamic>> q, Lecteur l) =>
      l.campus.isEmpty ? q : q.where('campusId', whereIn: l.campus);

  Query<Map<String, dynamic>> _requete(ListeReseau liste, Lecteur l) {
    Query<Map<String, dynamic>> chez(String c) =>
        _c(c).where('institutionId', isEqualTo: l.institution);
    return switch (liste) {
      ListeReseau.offres => _c('offres')
          .where('statut', isEqualTo: 'publiee')
          .orderBy('publieeLe', descending: true),
      // Trente valeurs au plus dans une requête : au-delà, toutes les offres
      // sont lues plutôt que d'en taire certaines.
      ListeReseau.offresDomaine => l.cles.isEmpty || l.cles.length > 30
          ? _requete(ListeReseau.offres, l)
          : _c('offres')
              .where('statut', isEqualTo: 'publiee')
              .where('disciplines', arrayContainsAny: l.cles)
              .orderBy('publieeLe', descending: true),
      ListeReseau.mesDisponibilites => _c('disponibilites')
          .where('uid', isEqualTo: l.uid)
          .orderBy('majLe', descending: true),
      ListeReseau.mesCandidatures => _c('candidatures')
          .where('uid', isEqualTo: l.uid)
          .orderBy('majLe', descending: true),
      ListeReseau.mesFils => _c('fils')
          .where('enseignantId', isEqualTo: l.uid)
          .orderBy('dernierLe', descending: true),
      ListeReseau.mesMissions => _c('engagements')
          .where('uid', isEqualTo: l.uid)
          .orderBy('debut', descending: true),
      ListeReseau.mesCvs => _c('cvs').where('uid', isEqualTo: l.uid),
      ListeReseau.mesPartages => _c('partages')
          .where('uid', isEqualTo: l.uid)
          .orderBy('partageLe', descending: true),
      ListeReseau.mesMarques => _c('boites/${l.uid}/offres'),
      ListeReseau.enseignants => _c('equipes/${l.institution}/disponibilites')
          .orderBy('publieeLe', descending: true),
      ListeReseau.favoris => _c('equipes/${l.institution}/favoris'),
      ListeReseau.offresEtablissement =>
        _campus(chez('offres'), l).orderBy('majLe', descending: true),
      ListeReseau.filsEtablissement => chez('fils')
          .where('recruteurs', arrayContains: l.uid)
          .orderBy('dernierLe', descending: true),
      ListeReseau.candidaturesEtablissement => chez('candidatures')
          .where('recruteurs', arrayContains: l.uid)
          .orderBy('majLe', descending: true),
      ListeReseau.missionsEtablissement =>
        _campus(chez('engagements'), l).orderBy('debut', descending: true),
    };
  }

  Stream<Tranche> lire(ListeReseau liste, Lecteur l, int limite) =>
      _requete(liste, l).limit(limite + 1).snapshots().map((s) => (
            elements: [
              for (final d in s.docs.take(limite)) Fiche(d.id, d.data()),
            ],
            encore: s.docs.length > limite,
          ));

  /// Un document du réseau, `null` s'il n'existe pas.
  Stream<Fiche?> document(String chemin) => _db
      .doc('reseau/v1/$chemin')
      .snapshots()
      .map((d) => d.exists ? Fiche(d.id, d.data()!) : null);

  Stream<List<Fiche>> collection(String chemin) => _c(chemin)
      .snapshots()
      .map((s) => [for (final d in s.docs) Fiche(d.id, d.data())]);

  /// Avis encore utiles, les plus récents d'abord.
  Stream<List<Fiche>> avis(String uid) => _c('boites/$uid/notifications')
      .orderBy('creeLe', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => [for (final d in s.docs) Fiche(d.id, d.data())]);

  /// Messages numérotés par le serveur : leur ordre ne dépend d'aucune horloge.
  FilPagine messages(String filId) =>
      FilPagine(_c('fils/$filId/messages'), champ: 'n');
}
