import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/models/absence_model.dart';
import 'package:uni_track/models/config_calcul_model.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/note_model.dart';
import 'package:uni_track/services/calcul_service.dart';

MatiereModel matiere(
        {bool aTP = true, String id = 'm', int coef = 1, int credits = 6}) =>
    MatiereModel(
      id: id,
      moduleId: '',
      enseignantId: '',
      nom: id,
      credits: credits,
      coefficient: coef,
      aTP: aTP,
      statut: StatutMatiere.active,
    );

NoteModel note(
        {double? td, double? tp, double? ex, String m = 'm', String e = 'e'}) =>
    NoteModel(id: '', etudiantId: e, matiereId: m, td: td, tp: tp, examen: ex);

void main() {
  final calcul = CalculService();
  final config = ConfigCalculModel.parDefaut();

  group('Moyenne de matière', () {
    test('avec TP : 30 / 20 / 50', () {
      expect(
          calcul.calculerMoyenneMatiere(
              note(td: 10, tp: 20, ex: 12), matiere(), config),
          closeTo(13, 1e-9));
    });
    test('sans TP, 20 partout donne 20', () {
      // Les anciens poids par défaut plafonnaient ces matières à 12/20.
      expect(
          calcul.calculerMoyenneMatiere(
              note(td: 20, ex: 20), matiere(aTP: false), config),
          closeTo(20, 1e-9));
    });
    test('provisoire : ignore l\'examen pas encore passé', () {
      expect(calcul.moyenneProvisoire(note(td: 10, tp: 15), matiere(), config),
          closeTo(12, 1e-9));
    });
    test('provisoire : aucune note', () {
      expect(calcul.moyenneProvisoire(null, matiere(), config), isNull);
      expect(calcul.moyenneProvisoire(note(), matiere(), config), isNull);
    });
  });

  group('Note d\'examen à viser', () {
    test('valeur exacte', () {
      final ex = calcul.examenPourAtteindre(
          10, note(td: 10, tp: 10), matiere(), config)!;
      expect(ex, closeTo(10, 1e-9));
      expect(
          calcul.calculerMoyenneMatiere(
              note(td: 10, tp: 10, ex: ex), matiere(), config),
          closeTo(10, 1e-9));
    });
    test('hors d\'atteinte : supérieure à 20', () {
      expect(
          calcul.examenPourAtteindre(15, note(td: 0, tp: 0), matiere(), config),
          greaterThan(20));
    });
    test('déjà acquis : 0, examen passé : null', () {
      expect(
          calcul.examenPourAtteindre(
              5, note(td: 20, tp: 20), matiere(), config),
          0);
      expect(calcul.examenPourAtteindre(5, note(ex: 3), matiere(), config),
          isNull);
    });
  });

  test('moyenne générale pondérée, sans les matières non notées', () {
    expect(calcul.moyenneGenerale([(10, 1), (16, 2), (null, 5)]),
        closeTo(14, 1e-9));
    expect(calcul.moyenneGenerale([(null, 5)]), isNull);
  });

  test('mentions et statuts aux bornes', () {
    expect(calcul.getMention(16, config), 'Très Bien');
    expect(calcul.getMention(15.99, config), 'Bien');
    expect(calcul.getMention(9.99, config), 'Insuffisant');
    expect(calcul.getStatut(10, config), 'Admis');
    expect(calcul.getStatut(8, config), 'Rattrapage');
    expect(calcul.getStatut(7.99, config), 'Ajourné');
  });

  test('résultat définitif : note absente à 0, crédits des matières validées',
      () {
    final r = calcul.calculerResultat(
      etudiantId: 'e',
      semestre: 'S1',
      anneeUniv: '2025-2026',
      matieres: [
        matiere(id: 'a', coef: 3),
        matiere(id: 'b', aTP: false, credits: 4)
      ],
      notes: [
        note(m: 'a', td: 12, tp: 12, ex: 12),
        note(m: 'b', e: 'un autre', td: 20, ex: 20),
      ],
      absences: [
        AbsenceModel(
            id: '',
            etudiantId: 'e',
            matiereId: 'a',
            date: DateTime(2025),
            justifiee: false),
      ],
      config: config,
      publieAt: DateTime(2026),
    );
    expect(r.moyenneGenerale, closeTo(9, 1e-9));
    expect(r.credits, 6);
    expect(r.statut, 'Rattrapage');
    expect(r.lignes.map((l) => l['absences']), [1, 0]);
    expect(r.publie, isTrue);
  });
}
