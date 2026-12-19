import '../models/config_calcul_model.dart';
import '../models/note_model.dart';
import '../models/matiere_model.dart';
import '../models/absence_model.dart';
import '../models/resultat_model.dart';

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

  // Calcule la moyenne d'un module (pondérée par crédits)
  double calculerMoyenneModule(
    List<double> moyennesMatieres,
    List<int> credits,
  ) {
    double total = 0;
    int totalCredits = 0;

    for (int i = 0; i < moyennesMatieres.length; i++) {
      total += moyennesMatieres[i] * credits[i];
      totalCredits += credits[i];
    }

    return totalCredits == 0 ? 0 : total / totalCredits;
  }

  // Vérifie si une matière est validée
  bool estMatiereValidee(double moyenne, ConfigCalculModel config) =>
      moyenne >= config.seuilMatiere;

  // Vérifie si un module est validé
  bool estModuleValide(double moyenneModule, double seuil) =>
      moyenneModule >= seuil;

  // Calcule le taux d'absence en pourcentage
  double calculerTauxAbsence(int absences, int totalSeances) =>
      totalSeances == 0 ? 0 : (absences / totalSeances) * 100;

  // Interdit d'examen si taux > seuil config
  bool estInterditeExamen(double taux, ConfigCalculModel config) =>
      taux > config.tauxAbsenceMax;

  // Détermine la mention selon la moyenne
  String getMention(double moyenne, ConfigCalculModel config) {
    final m = config.mentions;
    if (moyenne >= (m['tb'] ?? 16)) return 'Très Bien';
    if (moyenne >= (m['bien'] ?? 14)) return 'Bien';
    if (moyenne >= (m['ab'] ?? 12)) return 'Assez Bien';
    if (moyenne >= (m['passable'] ?? 10)) return 'Passable';
    return 'Insuffisant';
  }

  // Prédiction IA : probabilité de valider le module
  double predireValidation(double moyenneActuelle, double seuilModule) {
    if (moyenneActuelle >= seuilModule) return 1.0;
    final ratio = moyenneActuelle / seuilModule;
    return (ratio * ratio).clamp(0.0, 1.0);
  }

  // Note examen minimum pour valider le module
  double noteExamRequise(
    double moyenneTDTP,
    double seuilModule,
    double poidsExam,
    double poidsTDTP,
  ) {
    return ((seuilModule - moyenneTDTP * poidsTDTP) / poidsExam).clamp(0, 20);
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

  /// Note d'examen nécessaire pour atteindre [seuil], `null` si l'examen est
  /// déjà noté. Une valeur supérieure à 20 signifie « hors d'atteinte ».
  double? examenPourAtteindre(
    double seuil,
    NoteModel? note,
    MatiereModel matiere,
    ConfigCalculModel config,
  ) {
    if (note?.examen != null) return null;
    final poidsExam = matiere.aTP ? config.poidsExam : config.poidsExamSansTP;
    if (poidsExam == 0) return null;
    final acquis = matiere.aTP
        ? (note?.td ?? 0) * config.poidsTD + (note?.tp ?? 0) * config.poidsTP
        : (note?.td ?? 0) * config.poidsTDsansTP;
    final requise = (seuil - acquis) / poidsExam;
    return requise < 0 ? 0 : requise;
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

  /// « Admis » au-dessus du seuil de semestre, « Rattrapage » entre le seuil
  /// de matière et celui du semestre, « Ajourné » en dessous.
  String getStatut(double moyenne, ConfigCalculModel config) {
    if (moyenne >= config.seuilSemestre) return 'Admis';
    if (moyenne >= config.seuilMatiere) return 'Rattrapage';
    return 'Ajourné';
  }

  /// Vrai si une note attendue n'a pas été saisie.
  bool notesManquantes(NoteModel? note, MatiereModel matiere) =>
      note == null ||
      note.td == null ||
      note.examen == null ||
      (matiere.aTP && note.tp == null);

  /// Résultat définitif d'un étudiant. Une note absente compte pour 0.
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
    );
  }
}
