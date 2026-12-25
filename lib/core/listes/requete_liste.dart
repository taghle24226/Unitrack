import 'normaliser.dart';

/// Ordre et filtres d'une liste. Chaque filtre demande un index avec le champ
/// de tri : `test/unit/listes_test.dart` compare cette table à
/// `firestore.indexes.json`.
typedef FormeListe = ({
  String tri,
  bool recent,
  Set<String> filtres,
  bool parCampus,
  bool cherchable,
});

FormeListe _forme(String tri,
        {bool recent = true,
        Set<String> filtres = const {},
        bool parCampus = false,
        bool cherchable = true}) =>
    (
      tri: tri,
      recent: recent,
      filtres: filtres,
      parCampus: parCampus,
      cherchable: cherchable,
    );

final formesListes = <String, FormeListe>{
  'inscriptions': _forme('nom',
      recent: false,
      filtres: {'promoId', 'statut', 'uid', 'groupe'},
      parCampus: true),
  'members': _forme('nom', recent: false, filtres: {'statut'}, parCampus: true),
  'classes': _forme('nom', recent: false, filtres: {'archivee'}),
  'candidatures': _forme('deposeeLe', filtres: {'statut', 'filiere'}),
  'documents': _forme('emisLe', filtres: {'type', 'etudiantId'}),
  'reclamations': _forme('deposeeLe',
      filtres: {'statut', 'objet', 'etudiantId'}, parCampus: true),
  'frais': _forme('creeLe',
      filtres: {'statut', 'promoId', 'etudiantId'}, parCampus: true),
  'encaissements':
      _forme('le', filtres: {'statut', 'etudiantId'}, parCampus: true),
  'clotures': _forme('le', cherchable: false),
  'tickets': _forme('majLe', filtres: {'statut'}, cherchable: false),
  'journal': _forme('le', cherchable: false),
  'acces_support': _forme('demandeLe', cherchable: false),
  'annonces_plateforme': _forme('publieeLe', cherchable: false),
};

/// Ce qu'on demande au serveur : une collection, des filtres exacts et un
/// texte cherché. Deux demandes identiques partagent la même lecture.
class RequeteListe {
  final String collection;

  /// Valeur exacte, ou plusieurs valeurs acceptées.
  final Map<String, Object> filtres;

  /// Membres ayant ce rôle.
  final String role;
  final String recherche;

  RequeteListe(this.collection,
      {this.filtres = const {}, this.role = '', String recherche = ''})
      : recherche = motCle(recherche),
        assert(formesListes.containsKey(collection)),
        assert(filtres.keys.every(formesListes[collection]!.filtres.contains));

  FormeListe get forme => formesListes[collection]!;

  RequeteListe avec({Map<String, Object>? filtres, String? recherche}) =>
      RequeteListe(collection,
          filtres: {...this.filtres, ...?filtres},
          role: role,
          recherche: recherche ?? this.recherche);

  /// Une liste de valeurs n'est pas égale à sa copie : on compare le texte.
  late final String _cle = [
    collection,
    role,
    recherche,
    ...[for (final f in filtres.entries) '${f.key}=${f.value}']..sort(),
  ].join('\n');

  @override
  bool operator ==(Object other) => other is RequeteListe && other._cle == _cle;

  @override
  int get hashCode => _cle.hashCode;
}
