import '../models/absence_model.dart';
import '../models/config_calcul_model.dart';
import '../models/matiere_model.dart';
import '../models/note_model.dart';
import '../models/parse.dart';
import '../models/resultat_model.dart';

enum EtatObjectif {
  /// L'examen est déjà noté : il n'y a plus rien à viser.
  dejaPasse,

  /// L'examen ne compte pas dans cette matière.
  poidsNul,

  /// Objectif atteint quelle que soit la note d'examen.
  dejaAtteint,
  atteignable,

  /// Même 20 à l'examen ne suffit pas.
  horsAtteinte,

  /// Objectif supérieur à 20.
  objectifInvalide,
}

/// Résultat de [CalculService.viserExamen].
class ObjectifExamen {
  final EtatObjectif etat;

  /// Note d'examen conseillée (ou obtenue si l'examen est passé).
  final double? note;

  /// Moyenne de la matière recalculée avec [note].
  final double? moyenneObtenue;

  /// Composantes pas encore saisies, comptées 0 dans ce calcul.
  final List<String> manquantes;

  const ObjectifExamen({
    required this.etat,
    this.note,
    this.moyenneObtenue,
    this.manquantes = const [],
  });
}

class CalculService {
  // Calcule la moyenne d'une matière selon la config scolarité
  double calculerMoyenneMatiere(
    NoteModel note,
    MatiereModel matiere,
    ConfigCalculModel config,
  ) {
    if (matiere.aTP) {
      final td = note.td ?? 0;
      final tp = note.tp ?? 0;
      final ex = note.examen ?? 0;
      return td * config.poidsTD + tp * config.poidsTP + ex * config.poidsExam;
    } else {
      final td = note.td ?? 0;
      final ex = note.examen ?? 0;
      return td * config.poidsTDsansTP + ex * config.poidsExamSansTP;
    }
  }

  // Vérifie si une matière est validée
  bool estMatiereValidee(double moyenne, ConfigCalculModel config) =>
      atteint(moyenne, config.seuilMatiere);

  // Vérifie si la moyenne générale atteint le seuil officiel du semestre
  bool estSemestreValide(double moyenne, ConfigCalculModel config) =>
      atteint(moyenne, config.seuilSemestre);

  /// Compare à un seuil sans être trompé par les arrondis binaires :
  /// 0,3 + 0,2 + 0,5 ne fait pas toujours exactement 1.
  static bool atteint(double valeur, double seuil) => valeur >= seuil - 1e-9;

  // Détermine la mention selon la moyenne
  String getMention(double moyenne, ConfigCalculModel config) {
    final m = config.mentions;
    if (atteint(moyenne, lireDouble(m['tb']) ?? 16)) return 'Très Bien';
    if (atteint(moyenne, lireDouble(m['bien']) ?? 14)) return 'Bien';
    if (atteint(moyenne, lireDouble(m['ab']) ?? 12)) return 'Assez Bien';
    if (atteint(moyenne, lireDouble(m['passable']) ?? 10)) return 'Passable';
    return 'Insuffisant';
  }

  /// Moyenne sur les seules notes déjà saisies, `null` s'il n'y en a aucune.
  ///
  /// En cours de semestre, compter 0 pour un examen pas encore passé
  /// afficherait une moyenne trompeuse.
  double? moyenneProvisoire(
    NoteModel? note,
    MatiereModel matiere,
    ConfigCalculModel config,
  ) {
    if (note == null) return null;
    final composantes = matiere.aTP
        ? [
            (note.td, config.poidsTD),
            (note.tp, config.poidsTP),
            (note.examen, config.poidsExam),
          ]
        : [
            (note.td, config.poidsTDsansTP),
            (note.examen, config.poidsExamSansTP),
          ];
    double total = 0, poids = 0;
    for (final (valeur, p) in composantes) {
      if (valeur == null) continue;
      total += valeur * p;
      poids += p;
    }
    return poids == 0 ? null : total / poids;
  }

  /// Note d'examen à viser pour que la moyenne de la matière atteigne
  /// [objectif].
  ///
  /// La note est arrondie au [pas] supérieur, puis vérifiée en recalculant la
  /// moyenne : 10,04 donne 10,1 et jamais 10,0. Un TD ou un TP pas encore saisi
  /// compte pour 0, et figure dans `manquantes` pour que l'écran le dise.
  ObjectifExamen viserExamen(
    double objectif,
    NoteModel? note,
    MatiereModel matiere,
    ConfigCalculModel config, {
    double pas = 0.1,
  }) {
    final manquantes = [
      if (note?.td == null) 'TD',
      if (matiere.aTP && note?.tp == null) 'TP',
    ];
    double moyenneAvec(double examen) => calculerMoyenneMatiere(
          NoteModel(
              id: '',
              etudiantId: '',
              matiereId: matiere.id,
              td: note?.td,
              tp: note?.tp,
              examen: examen),
          matiere,
          config,
        );
    ObjectifExamen issue(EtatObjectif etat, {double? note}) => ObjectifExamen(
          etat: etat,
          note: note,
          moyenneObtenue: note == null ? null : moyenneAvec(note),
          manquantes: manquantes,
        );

    if (objectif > 20) return issue(EtatObjectif.objectifInvalide);
    if (note?.examen != null) {
      return issue(EtatObjectif.dejaPasse, note: note!.examen);
    }
    final poids = matiere.aTP ? config.poidsExam : config.poidsExamSansTP;
    if (atteint(moyenneAvec(0), objectif)) {
      return issue(EtatObjectif.dejaAtteint, note: 0);
    }
    if (poids <= 0) return issue(EtatObjectif.poidsNul);
    if (!atteint(moyenneAvec(20), objectif)) {
      return issue(EtatObjectif.horsAtteinte);
    }
    final exacte = (objectif - moyenneAvec(0)) / poids;
    // Compté en nombre de pas entiers : 101 × 0,1 et non dix sommes de 0,1.
    var n = (exacte / pas - 1e-9).ceil();
    double conseil() => double.parse((n * pas).toStringAsFixed(4)).clamp(0, 20);
    while (!atteint(moyenneAvec(conseil()), objectif) && conseil() < 20) {
      n++;
    }
    return issue(EtatObjectif.atteignable, note: conseil());
  }

  /// Moyenne pondérée par les coefficients, `null` sans aucune note.
  double? moyenneGenerale(Iterable<(double?, int)> moyennesEtCoefficients) {
    double total = 0;
    int coefficients = 0;
    for (final (moyenne, coefficient) in moyennesEtCoefficients) {
      if (moyenne == null) continue;
      total += moyenne * coefficient;
      coefficients += coefficient;
    }
    return coefficients == 0 ? null : total / coefficients;
  }

  /// Total des crédits acquis sur tous les résultats publiés.
  ///
  /// Une matière validée deux fois (redoublement) ne rapporte ses crédits
  /// qu'une fois. Un ancien bulletin ne dit pas quelles matières sont validées :
  /// son total est alors repris tel quel.
  int creditsCumules(Iterable<ResultatModel> resultats) {
    final comptees = <String>{};
    var total = 0;
    for (final r in resultats) {
      if (r.lignes.isEmpty || r.lignes.any((l) => l['validee'] is! bool)) {
        total += r.credits;
        continue;
      }
      for (final l in r.lignes) {
        if (l['validee'] == true &&
            comptees.add('${l['matiereId'] ?? l['matiere']}')) {
          total += lireInt(l['credits']) ?? 0;
        }
      }
    }
    return total;
  }

  /// « Admis » au-dessus du seuil de semestre, « Rattrapage » entre le seuil
  /// de matière et celui du semestre, « Ajourné » en dessous.
  String getStatut(double moyenne, ConfigCalculModel config) {
    if (estSemestreValide(moyenne, config)) return 'Admis';
    if (estMatiereValidee(moyenne, config)) return 'Rattrapage';
    return 'Ajourné';
  }

  /// Vrai si une note attendue n'a pas été saisie.
  bool notesManquantes(NoteModel? note, MatiereModel matiere) =>
      note == null ||
      note.td == null ||
      note.examen == null ||
      (matiere.aTP && note.tp == null);

  /// Résultat d'un étudiant, définitif une fois publié. Une note absente
  /// compte pour 0 et la ligne est marquée `incomplete`.
  ResultatModel calculerResultat({
    required String etudiantId,
    required String semestre,
    required String anneeUniv,
    required List<MatiereModel> matieres,
    required List<NoteModel> notes,
    required List<AbsenceModel> absences,
    required ConfigCalculModel config,
    required DateTime publieAt,
  }) {
    final lignes = <Map<String, dynamic>>[];
    final moyennes = <(double?, int)>[];
    int credits = 0;
    for (final matiere in matieres) {
      final note = notes
              .where((n) =>
                  n.etudiantId == etudiantId && n.matiereId == matiere.id)
              .firstOrNull ??
          NoteModel(id: '', etudiantId: etudiantId, matiereId: matiere.id);
      final moyenne = calculerMoyenneMatiere(note, matiere, config);
      if (estMatiereValidee(moyenne, config)) credits += matiere.credits;
      moyennes.add((moyenne, matiere.coefficient));
      lignes.add({
        'matiere': matiere.nom,
        'matiereId': matiere.id,
        'validee': estMatiereValidee(moyenne, config),
        'incomplete': notesManquantes(note, matiere),
        'coefficient': matiere.coefficient,
        'credits': matiere.credits,
        'td': note.td,
        'tp': note.tp,
        'exam': note.examen,
        'moyenne': moyenne,
        'absences': absences
            .where(
                (a) => a.etudiantId == etudiantId && a.matiereId == matiere.id)
            .length,
      });
    }
    final generale = moyenneGenerale(moyennes) ?? 0;
    return ResultatModel(
      id: '',
      etudiantId: etudiantId,
      semestre: semestre,
      anneeUniv: anneeUniv,
      moyenneGenerale: generale,
      mention: getMention(generale, config),
      statut: getStatut(generale, config),
      publie: true,
      verrouille: true,
      publieAt: publieAt,
      credits: credits,
      lignes: lignes,
      seuilMatiere: config.seuilMatiere,
      seuilSemestre: config.seuilSemestre,
    );
  }
}
