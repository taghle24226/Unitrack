import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/fiche.dart';
import 'requete_liste.dart';

/// Une page de dossiers. [suite] : curseur de la page suivante, ou `null` si
/// c'est la dernière.
typedef PageDossiers = ({List<Fiche> fiches, DocumentSnapshot? suite});

/// Lecture des listes d'un établissement, page par page. Rien n'est chargé
/// au-delà de ce qui s'affiche ; les totaux sont comptés par le serveur.
class DepotListes {
  final FirebaseFirestore _db;
  final String institutionId;

  /// Campus d'une délégation limitée : les règles exigent que la requête s'y
  /// restreigne.
  final List<String> campus;

  const DepotListes(this._db,
      {required this.institutionId, this.campus = const []});

  Query<Map<String, dynamic>> _filtree(RequeteListe r) {
    if (institutionId.isEmpty) throw StateError('Aucun établissement ouvert');
    Query<Map<String, dynamic>> q =
        _db.collection('institutions/$institutionId/${r.collection}');
    for (final f in r.filtres.entries) {
      q = f.value is List
          ? q.where(f.key, whereIn: f.value as List)
          : q.where(f.key, isEqualTo: f.value);
    }
    if (r.recherche.isNotEmpty) {
      q = q.where('recherche',
          arrayContains:
              r.role.isEmpty ? r.recherche : '${r.role}:${r.recherche}');
    } else if (r.role.isNotEmpty) {
      q = q.where('roles', arrayContains: r.role);
    }
    // Ses propres dossiers se lisent sans délégation.
    if (r.forme.parCampus &&
        campus.isNotEmpty &&
        !r.filtres.containsKey('etudiantId')) {
      q = q.where('campusId', whereIn: campus);
    }
    return q;
  }

  /// Triée par le champ de la liste, puis par identifiant : deux dossiers de
  /// même date gardent toujours le même ordre.
  Query<Map<String, dynamic>> _triee(RequeteListe r) => _filtree(r)
      .orderBy(r.forme.tri, descending: r.forme.recent)
      .orderBy(FieldPath.documentId, descending: r.forme.recent);

  Stream<PageDossiers> page(RequeteListe r,
      {DocumentSnapshot? apres, int parPage = 25}) {
    var q = _triee(r);
    if (apres != null) q = q.startAfterDocument(apres);
    // Un dossier de plus dit s'il existe une page suivante.
    return q.limit(parPage + 1).snapshots().map((s) {
      final docs = s.docs.take(parPage).toList();
      return (
        fiches: [for (final d in docs) Fiche(d.id, d.data())],
        suite: s.docs.length > parPage ? docs.last : null,
      );
    });
  }

  Future<int> total(RequeteListe r) async =>
      (await _filtree(r).count().get()).count ?? 0;

  Future<int> somme(RequeteListe r, String champ) async =>
      ((await _filtree(r).aggregate(sum(champ)).get()).getSum(champ) ?? 0)
          .round();

  /// Tout ce qui correspond, pour un export demandé par la personne.
  Future<List<Fiche>> tout(RequeteListe r, {int parLot = 300}) async {
    final fiches = <Fiche>[];
    DocumentSnapshot? apres;
    while (true) {
      var q = _triee(r);
      if (apres != null) q = q.startAfterDocument(apres);
      final s = await q.limit(parLot).get();
      fiches.addAll([for (final d in s.docs) Fiche(d.id, d.data())]);
      if (s.docs.length < parLot) return fiches;
      apres = s.docs.last;
    }
  }
}
