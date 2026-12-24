import '../models/note_model.dart';
import '../models/parse.dart';
import '../models/promo.dart';
import '../models/resultat_model.dart';

/// Identifie la note d'un étudiant dans une matière.
typedef CleNote = (String etudiantId, String matiereId);

typedef NotesPeriode = ({
  /// Notes de l'année demandée, une par étudiant et par matière.
  Map<CleNote, NoteModel> retenues,

  /// Notes sans année dont l'origine n'est pas certaine. Elles ne sont jamais
  /// comptées : l'écran les signale, et une nouvelle saisie les remplace.
  List<NoteModel> ambigues,
});

/// Choisit les notes qui appartiennent à l'année [annee].
///
/// Une matière est réutilisée d'une année à l'autre et un étudiant peut la
/// redoubler : la note porte donc son année. Les anciennes notes ne l'ont pas.
/// L'une d'elles n'est retenue que si tout concorde : dernière modification
/// pendant [annee], et aucun résultat déjà publié pour cette matière une autre
/// année ([dejaPubliees], voir [matieresDejaPubliees]). Sinon on ne devine pas.
NotesPeriode notesDePeriode(
  Iterable<NoteModel> notes,
  String annee, {
  Set<CleNote> dejaPubliees = const {},
}) {
  final retenues = <CleNote, NoteModel>{};
  final anciennes = <CleNote, NoteModel>{};
  for (final n in notes) {
    final cle = (n.etudiantId, n.matiereId);
    if (n.anneeUniv == annee) {
      retenues[cle] = n;
    } else if (n.anneeUniv.isEmpty && !n.estVide) {
      anciennes[cle] = n;
    }
  }
  final ambigues = <NoteModel>[];
  anciennes.forEach((cle, n) {
    if (retenues.containsKey(cle)) return;
    final modifiee = n.updatedAt == null || n.updatedAt == dateInconnue
        ? null
        : Semestre.anneeUniversitaire(n.updatedAt!);
    // Modifiée pour la dernière fois avant cette année : elle n'en fait pas
    // partie, il n'y a aucun doute.
    if (modifiee != null && modifiee.compareTo(annee) < 0) return;
    if (modifiee == annee && !dejaPubliees.contains(cle)) {
      retenues[cle] = n;
    } else {
      ambigues.add(n);
    }
  });
  return (retenues: retenues, ambigues: ambigues);
}

/// Matières figurant dans un résultat publié une autre année que [annee].
///
/// Les anciens bulletins ne citent que le nom de la matière : [nomParId] fait
/// alors le lien.
Set<CleNote> matieresDejaPubliees(
  Iterable<ResultatModel> resultats,
  String annee,
  Map<String, String> nomParId,
) {
  final idsParNom = <String, List<String>>{};
  nomParId.forEach((id, nom) => idsParNom.putIfAbsent(nom, () => []).add(id));
  return {
    for (final r in resultats)
      if (r.anneeUniv != annee)
        for (final l in r.lignes)
          if (l['matiereId'] is String)
            (r.etudiantId, l['matiereId'] as String)
          else
            for (final id in idsParNom['${l['matiere']}'] ?? const <String>[])
              (r.etudiantId, id),
  };
}
