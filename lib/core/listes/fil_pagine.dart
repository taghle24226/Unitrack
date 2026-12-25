import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/fiche.dart';

/// [elements] du plus ancien au plus récent. [encore] : il en existe de plus
/// anciens. [charge] : ils sont en cours de lecture.
typedef EtatFil = ({List<Fiche> elements, bool encore, bool charge});

/// Fil de messages lu par la fin, une tranche à la fois.
///
/// Les tranches se touchent sans se recouvrir : chacune va d'un message précis
/// au suivant. Un message qui arrive pendant la lecture rejoint la première
/// tranche, sans repousser les autres : rien n'est lu deux fois ni sauté. Le
/// serveur trie par date puis par identifiant, l'ordre de deux messages du
/// même instant est donc toujours le même.
class FilPagine {
  final Query<Map<String, dynamic>> _base;
  final String champ;
  final int parPage;

  final _sortie = StreamController<EtatFil>();
  final _tranches = <List<Fiche>>[];
  final _ecoutes = <StreamSubscription<Object?>>[];

  /// Dernier message de la tranche la plus ancienne.
  DocumentSnapshot? _borne;

  /// Messages d'avant l'horodatage du serveur, ignorés par un tri par date.
  List<Fiche> _sansDate = const [];
  bool _encore = false, _charge = false, _ferme = false;

  FilPagine(this._base, {this.champ = 'le', this.parPage = 50}) {
    precedents();
  }

  Stream<EtatFil> get etats => _sortie.stream;

  Query<Map<String, dynamic>> get _triee => _base
      .orderBy(champ, descending: true)
      .orderBy(FieldPath.documentId, descending: true);

  /// Lit la tranche précédente. Au premier appel, la plus récente.
  Future<void> precedents() async {
    if (_charge || _ferme || (_tranches.isNotEmpty && !_encore)) return;
    _charge = true;
    if (_tranches.isNotEmpty) _emettre();
    try {
      final depart = _borne;
      var q = _triee;
      if (depart != null) q = q.startAfterDocument(depart);
      final docs = (await q.limit(parPage + 1).get()).docs;
      if (_ferme) return;
      _encore = docs.length > parPage;
      if (_encore) {
        _borne = docs[parPage - 1];
        q = q.endAtDocument(_borne!);
      } else {
        _sansDate = await _lireSansDate();
        if (_ferme) return;
      }
      final rang = _tranches.length;
      _tranches.add([
        for (final d in docs.take(parPage)) Fiche(d.id, d.data()),
      ]);
      _charge = false;
      _emettre();
      _ecoutes.add(q.snapshots().listen((s) {
        _tranches[rang] = [for (final d in s.docs) Fiche(d.id, d.data())];
        _emettre();
      }, onError: _echec));
    } catch (e, pile) {
      _charge = false;
      _echec(e, pile);
    }
  }

  /// Le serveur écarte d'un tri les documents sans date. On ne les cherche que
  /// s'il en existe, une fois arrivé au début du fil.
  Future<List<Fiche>> _lireSansDate() async {
    try {
      final tous = (await _base.count().get()).count ?? 0;
      final dates = (await _triee.count().get()).count ?? 0;
      final trouves = <Fiche>[];
      DocumentSnapshot? apres;
      while (trouves.length < tous - dates) {
        Query<Map<String, dynamic>> q = _base.orderBy(FieldPath.documentId);
        if (apres != null) q = q.startAfterDocument(apres);
        final docs = (await q.limit(300).get()).docs;
        trouves.addAll([
          for (final d in docs)
            if (!d.data().containsKey(champ)) Fiche(d.id, d.data()),
        ]);
        if (docs.length < 300) break;
        apres = docs.last;
      }
      return trouves;
    } on FirebaseException {
      // Hors connexion, rien ne se compte : le reste du fil s'affiche.
      return const [];
    }
  }

  void _emettre() {
    if (_ferme) return;
    final vus = <String>{};
    _sortie.add((
      elements: [
        for (final f in _sansDate)
          if (vus.add(f.id)) f,
        for (final t in _tranches.reversed)
          for (final f in t.reversed)
            if (vus.add(f.id)) f,
      ],
      encore: _encore,
      charge: _charge,
    ));
  }

  void _echec(Object e, StackTrace pile) {
    if (!_ferme) _sortie.addError(e, pile);
  }

  void fermer() {
    _ferme = true;
    for (final e in _ecoutes) {
      e.cancel();
    }
    _sortie.close();
  }
}
