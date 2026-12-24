import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/utils/nombres.dart';
import 'package:uni_track/models/absence_model.dart';
import 'package:uni_track/models/config_calcul_model.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/note_model.dart';
import 'package:uni_track/models/resultat_model.dart';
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
    final sansTp = matiere(aTP: false);

    test('valeur exacte', () {
      final o = calcul.viserExamen(10, note(td: 10, tp: 10), matiere(), config);
      expect(o.etat, EtatObjectif.atteignable);
      expect(o.note, 10);
      expect(o.moyenneObtenue, closeTo(10, 1e-9));
    });

    test('10,04 au pas de 0,1 donne 10,1', () {
      // (8 − 4,94 × 0,4) / 0,6 = 10,04
      final o = calcul.viserExamen(8, note(td: 4.94), sansTp, config);
      expect(o.note, 10.1);
      expect(o.moyenneObtenue, greaterThanOrEqualTo(8));
    });

    test('la note conseillée atteint toujours l\'objectif, sans excès', () {
      for (final m in [matiere(), sansTp]) {
        for (var td = 0.0; td <= 20; td += 0.37) {
          for (final objectif in [8.0, 8.5, 10.0, 12.25, 14.0]) {
            final n = note(td: td, tp: 9.3);
            final o = calcul.viserExamen(objectif, n, m, config);
            if (o.etat != EtatObjectif.atteignable) continue;
            double avec(double ex) => calcul.calculerMoyenneMatiere(
                note(td: td, tp: 9.3, ex: ex), m, config);
            expect(CalculService.atteint(avec(o.note!), objectif), isTrue,
                reason: 'td $td, objectif $objectif, note ${o.note}');
            expect(
                CalculService.atteint(avec(o.note! - 0.1), objectif), isFalse,
                reason: 'td $td, objectif $objectif, note ${o.note}');
          }
        }
      }
    });

    test('hors d\'atteinte', () {
      expect(calcul.viserExamen(15, note(td: 0, tp: 0), matiere(), config).etat,
          EtatObjectif.horsAtteinte);
    });

    test('déjà atteint, examen déjà passé', () {
      expect(
          calcul.viserExamen(5, note(td: 20, tp: 20), matiere(), config).etat,
          EtatObjectif.dejaAtteint);
      final passe = calcul.viserExamen(
          10, note(td: 10, tp: 10, ex: 3), matiere(), config);
      expect(passe.etat, EtatObjectif.dejaPasse);
      expect(passe.moyenneObtenue, closeTo(6.5, 1e-9));
    });

    test('examen de poids nul', () {
      final bareme = ConfigCalculModel.fromMap(
          const {'poidsTDsansTP': 1, 'poidsExamSansTP': 0});
      expect(calcul.viserExamen(10, note(td: 8), sansTp, bareme).etat,
          EtatObjectif.poidsNul);
      expect(calcul.viserExamen(10, note(td: 12), sansTp, bareme).etat,
          EtatObjectif.dejaAtteint);
    });

    test('TD ou TP manquant : signalé', () {
      expect(calcul.viserExamen(8, note(td: 12), matiere(), config).manquantes,
          ['TP']);
      expect(calcul.viserExamen(8, null, sansTp, config).manquantes, ['TD']);
    });

    test('objectif supérieur à 20', () {
      expect(calcul.viserExamen(20.5, note(td: 20), sansTp, config).etat,
          EtatObjectif.objectifInvalide);
      expect(calcul.viserExamen(20, note(td: 20), sansTp, config).note, 20);
    });
  });

  group('Seuils', () {
    final bareme = ConfigCalculModel.fromMap(
        const {'seuilSemestre': 12, 'seuilMatiere': 8.5});
    test('seuil 12 : 11 est en rattrapage, pas admis', () {
      expect(calcul.estSemestreValide(11, bareme), isFalse);
      expect(calcul.getStatut(11, bareme), 'Rattrapage');
      expect(calcul.getStatut(12, bareme), 'Admis');
      expect(calcul.getStatut(8.49, bareme), 'Ajourné');
    });
    test('un arrondi binaire ne fait pas perdre un seuil atteint', () {
      // 0,1 + 0,2 + 0,7 = 0,9999999999999999
      final poids = ConfigCalculModel.fromMap(
          const {'poidsTD': 0.1, 'poidsTP': 0.2, 'poidsExam': 0.7});
      final m = calcul.calculerMoyenneMatiere(
          note(td: 10, tp: 10, ex: 10), matiere(), poids);
      expect(calcul.getStatut(m, poids), 'Admis');
    });
    test('l\'affichage ne fait pas croire qu\'un seuil est atteint', () {
      expect(moyenneTexte(9.996, seuil: 10), '9.99');
      expect(moyenneTexte(9.996), '10.00');
      expect(moyenneTexte(10, seuil: 10), '10.00');
      expect([8.5, 10.0, 10.04, 0.0, 20.0].map(nombre),
          ['8.5', '10', '10.04', '0', '20']);
    });
    test('module, crédits minimum et absences ne changent pas le statut', () {
      final autre = ConfigCalculModel.fromMap(const {
        'seuilModule': 20,
        'creditsMinSemestre': 60,
        'tauxAbsenceMax': 0,
      });
      for (final m in [7.0, 9.0, 11.0]) {
        expect(calcul.getStatut(m, autre), calcul.getStatut(m, config));
      }
    });
  });

  test('crédits cumulés : une matière redoublée ne compte qu\'une fois', () {
    ResultatModel r(String annee, List<(String, bool, int)> lignes) =>
        ResultatModel(
          id: annee,
          etudiantId: 'e',
          semestre: 'S1',
          anneeUniv: annee,
          moyenneGenerale: 10,
          mention: '',
          statut: '',
          publie: true,
          verrouille: true,
          credits: lignes.fold(0, (s, l) => s + (l.$2 ? l.$3 : 0)),
          lignes: [
            for (final (id, validee, credits) in lignes)
              {'matiereId': id, 'validee': validee, 'credits': credits},
          ],
        );
    expect(
        calcul.creditsCumules([
          r('2024-2025', [('a', true, 6), ('b', false, 4)]),
          r('2025-2026', [('a', true, 6), ('b', true, 4)]),
        ]),
        10);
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
