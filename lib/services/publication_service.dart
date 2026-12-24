import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../models/publication_model.dart';
import '../models/resultat_model.dart';
import '../models/user_model.dart';

/// Publication refusée ou interrompue. Rien n'a changé pour les étudiants.
sealed class PublicationRefusee implements Exception {
  const PublicationRefusee();
}

/// Des résultats sont déjà publiés : il faut une rectification motivée.
class MotifRequis extends PublicationRefusee {
  const MotifRequis();
}

/// Un autre agent a publié depuis l'affichage de l'aperçu.
class VersionDepassee extends PublicationRefusee {
  final int version;
  const VersionDepassee(this.version);
}

/// Une publication est commencée et n'est pas terminée.
class PublicationInachevee extends PublicationRefusee {
  final PublicationModel publication;
  const PublicationInachevee(this.publication);
}

/// Un autre agent a repris la publication en cours de route.
class PublicationReprise extends PublicationRefusee {
  const PublicationReprise();
}

/// Tous les résultats ne sont pas arrivés sur le serveur.
class DepotIncomplet extends PublicationRefusee {
  final int recus, attendus;
  const DepotIncomplet(this.recus, this.attendus);
}

/// Publie les résultats d'une promotion par versions complètes.
///
/// 1. Le dossier `publications/{année_semestre_promo}` est réservé par une
///    transaction : un double clic ou un second agent est refusé.
/// 2. Les résultats sont déposés par lots dans `versions/{n}/resultats`, que
///    seule la scolarité peut lire. Une panne laisse un dossier « preparation »
///    que l'on peut reprendre.
/// 3. Le dépôt est recompté sur le serveur, puis `resultats` et le dossier
///    changent dans une même transaction : les étudiants voient la version
///    entière, ou rien.
///
/// Chaque version reste dans l'historique avec son auteur, son motif et
/// l'heure du serveur.
class PublicationService {
  final FirebaseFirestore _db;

  /// Appelé avant chaque lot : permet aux tests de simuler une panne.
  @visibleForTesting
  Future<void> Function(int lot)? avantLot;

  /// Établissement ouvert.
  final String institutionId;

  PublicationService(this._db, this.institutionId);

  CollectionReference<Map<String, dynamic>> _col(String nom) {
    if (institutionId.isEmpty) throw StateError('Aucun établissement ouvert');
    return _db.collection('institutions/$institutionId/$nom');
  }

  static const tailleLot = 400;

  DocumentReference<Map<String, dynamic>> _dossier(String id) =>
      _col('publications').doc(id);

  DocumentReference<Map<String, dynamic>> _version(String id, int version) =>
      _dossier(id).collection('versions').doc('$version');

  Stream<PublicationModel?> publication(String id) =>
      _dossier(id).snapshots().map((d) =>
          d.data() == null ? null : PublicationModel.fromMap(d.data()!, d.id));

  Stream<List<PublicationModel>> publications(String anneeUniv) =>
      _col('publications')
          .where('anneeUniv', isEqualTo: anneeUniv)
          .snapshots()
          .map((s) => [
                for (final d in s.docs)
                  PublicationModel.fromMap(d.data(), d.id),
              ]);

  Stream<List<VersionPublication>> historique(String id) =>
      _dossier(id).collection('versions').snapshots().map((s) => [
            for (final d in s.docs) VersionPublication.fromMap(d.data(), d.id),
          ]..sort((a, b) => b.version.compareTo(a.version)));

  /// Résultats d'une version de l'historique.
  Future<List<ResultatModel>> resultatsVersion(String id, int version) async {
    final s = await _version(id, version).collection('resultats').get();
    return [for (final d in s.docs) ResultatModel.fromMap(d.data(), d.id)];
  }

  /// Publie [resultats], ou les rectifie si [motif] est fourni.
  ///
  /// [versionVue] est la version finale affichée à l'agent (0 si aucune) :
  /// si elle a changé entre-temps, son aperçu est périmé et l'envoi est refusé.
  /// [anciens] sont les résultats publiés avant le versionnement ; ils
  /// deviennent la version 1 de l'historique.
  Future<PublicationModel> publier({
    required String anneeUniv,
    required String semestre,
    required String promoId,
    required List<ResultatModel> resultats,
    required UserModel auteur,
    required int versionVue,
    String motif = '',
    bool reprendre = false,
    List<ResultatModel> anciens = const [],
    void Function(double avancement)? progression,
  }) async {
    if (resultats.isEmpty) throw ArgumentError.value(resultats, 'resultats');
    final id = PublicationModel.idPour(anneeUniv, semestre, promoId);
    final jeton = _col('publications').doc().id;
    final raison = motif.trim();

    final (version, repriseAncienne) = await _db.runTransaction((tx) async {
      final doc = await tx.get(_dossier(id));
      final actuelle = doc.data() == null
          ? null
          : PublicationModel.fromMap(doc.data()!, doc.id);
      final finale = actuelle?.versionFinale ?? (anciens.isEmpty ? 0 : 1);
      if (finale != versionVue) throw VersionDepassee(finale);
      if (actuelle != null && actuelle.interrompue && !reprendre) {
        throw PublicationInachevee(actuelle);
      }
      if (finale > 0 && raison.isEmpty) throw const MotifRequis();
      final version = finale + 1;
      tx.set(_dossier(id), {
        'anneeUniv': anneeUniv,
        'semestre': semestre,
        'promoId': promoId,
        'version': version,
        'versionFinale': finale,
        'etat': EtatPublication.preparation.name,
        'jeton': jeton,
        'total': resultats.length,
        'auteurId': auteur.uid,
        'auteurNom': auteur.nomComplet,
        'motif': raison,
        'debutAt': FieldValue.serverTimestamp(),
      });
      return (version, finale == 1 && anciens.isNotEmpty);
    });

    if (repriseAncienne) await _archiverAnciens(id, anciens);

    final entete = {
      'etat': EtatPublication.preparation.name,
      'jeton': jeton,
      'total': resultats.length,
      'auteurId': auteur.uid,
      'auteurNom': auteur.nomComplet,
      'motif': raison,
      'debutAt': FieldValue.serverTimestamp(),
    };
    await _version(id, version).set(entete);

    final depot = _version(id, version).collection('resultats');
    Map<String, dynamic> donnees(ResultatModel r) => {
          ...r.toMap(),
          'publicationId': id,
          'version': version,
          'publieAt': FieldValue.serverTimestamp(),
        };
    // Une reprise peut porter sur moins d'étudiants que la tentative précédente.
    final attendus = {for (final r in resultats) r.etudiantId};
    final restes = [
      for (final d in (await depot.get()).docs)
        if (!attendus.contains(d.id)) d.reference,
    ];
    await _parLots(restes, (lot, ref) => lot.delete(ref));
    await _parLots(
      resultats,
      (lot, r) => lot.set(depot.doc(r.etudiantId), {
        ...donnees(r),
        'jeton': jeton,
      }),
      avant: avantLot,
      progression: progression,
    );

    final recus = (await depot
            .where('jeton', isEqualTo: jeton)
            .get(const GetOptions(source: Source.server)))
        .size;
    if (recus != attendus.length) {
      throw DepotIncomplet(recus, attendus.length);
    }

    await _db.runTransaction((tx) async {
      final doc = await tx.get(_dossier(id));
      if (doc.data()?['jeton'] != jeton) throw const PublicationReprise();
      for (final r in resultats) {
        tx.set(
            _col('resultats').doc('${anneeUniv}_${semestre}_${r.etudiantId}'),
            donnees(r));
      }
      final fin = {
        'etat': EtatPublication.finale.name,
        'valideeAt': FieldValue.serverTimestamp(),
      };
      tx
        ..update(_version(id, version), fin)
        ..update(_dossier(id), {...fin, 'versionFinale': version});
    }, timeout: const Duration(seconds: 60));
    progression?.call(1);
    return PublicationModel.fromMap(
        (await _dossier(id).get()).data() ?? const {}, id);
  }

  /// Copie dans l'historique ce que voyaient les étudiants avant la première
  /// rectification. L'original n'avait ni auteur ni motif : on ne les invente
  /// pas.
  Future<void> _archiverAnciens(String id, List<ResultatModel> anciens) async {
    final ref = _version(id, 1);
    if ((await ref.get()).exists) return;
    // L'en-tête est écrit en dernier : sa présence prouve que la copie est
    // complète.
    await _parLots(
      anciens,
      (lot, r) =>
          lot.set(ref.collection('resultats').doc(r.etudiantId), r.toMap()),
    );
    await ref.set({
      'etat': EtatPublication.finale.name,
      'origine': 'anterieure',
      'total': anciens.length,
      if (anciens.first.publieAt != null)
        'debutAt': Timestamp.fromDate(anciens.first.publieAt!),
    });
  }

  Future<void> _parLots<T>(
    List<T> elements,
    void Function(WriteBatch lot, T element) ajouter, {
    Future<void> Function(int lot)? avant,
    void Function(double)? progression,
  }) async {
    for (var i = 0; i < elements.length; i += tailleLot) {
      await avant?.call(i ~/ tailleLot);
      final lot = _db.batch();
      for (final e in elements.skip(i).take(tailleLot)) {
        ajouter(lot, e);
      }
      await lot.commit();
      progression?.call(
          (i + tailleLot).clamp(0, elements.length) / elements.length * 0.9);
    }
  }
}
