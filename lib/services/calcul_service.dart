import '../models/config_calcul_model.dart';
import '../models/note_model.dart';
import '../models/matiere_model.dart';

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
    return ((seuilModule - moyenneTDTP * poidsTDTP) / poidsExam)
        .clamp(0, 20);
  }
}
