import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/data/depot_fichiers.dart';
import 'package:uni_track/core/utils/dates.dart';
import 'package:uni_track/core/widgets/formulaire.dart';
import 'package:uni_track/models/absence_model.dart';
import 'package:uni_track/models/calendrier_model.dart';
import 'package:uni_track/models/config_calcul_model.dart';
import 'package:uni_track/models/cours_model.dart';
import 'package:uni_track/models/devoir_model.dart';
import 'package:uni_track/models/edt_model.dart';
import 'package:uni_track/models/etablissement_model.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/message_model.dart';
import 'package:uni_track/models/module_model.dart';
import 'package:uni_track/models/note_model.dart';
import 'package:uni_track/models/promo.dart';
import 'package:uni_track/models/rendu_model.dart';
import 'package:uni_track/models/resultat_model.dart';
import 'package:uni_track/models/salle_chat_model.dart';
import 'package:uni_track/models/seance.dart';
import 'package:uni_track/models/user_model.dart';
import 'package:uni_track/services/unitrack_repository.dart';

Seance seance(String debut, String fin,
        {String type = 'TD', String m = 'algo'}) =>
    Seance(
        heure: debut,
        fin: fin,
        matiere: 'Algo',
        salle: 'A',
        type: type,
        colorIdx: 0,
        matiereId: m);

void main() {
  test('un document vide ou mal typé ne fait planter aucun modèle', () {
    final lecteurs = <void Function(Map<String, dynamic>)>[
      (m) => UserModel.fromMap(m),
      (m) => ModuleModel.fromMap(m, 'x'),
      (m) => MatiereModel.fromMap(m, 'x'),
      (m) => CoursModel.fromMap(m, 'x'),
      (m) => DevoirModel.fromMap(m, 'x'),
      (m) => RenduModel.fromMap(m, 'x'),
      (m) => NoteModel.fromMap(m, 'x'),
      (m) => AbsenceModel.fromMap(m, 'x'),
      (m) => EdtModel.fromMap(m, 'x'),
      (m) => ResultatModel.fromMap(m, 'x'),
      (m) => MessageModel.fromMap(m, 'x'),
      (m) => SalleChatModel.fromMap(m, 'x'),
      (m) => ConfigCalculModel.fromMap(m),
    ];
    for (final lire in lecteurs) {
      expect(() => lire({}), returnsNormally);
      expect(
          () => lire({
                'createdAt': '2025-01-01',
                'deadline': null,
                'credits': '6',
                'td': '12,5',
                'creneaux': 'invalide',
                'lignes': 3,
                'date': 42,
              }),
          returnsNormally);
    }
  });

  test('aller-retour Firestore d\'un rendu', () {
    final r = RenduModel(
      id: 'd_e',
      devoirId: 'd',
      etudiantId: 'e',
      texte: 'ok',
      statut: StatutRendu.corrige,
      note: 12.5,
      feedback: 'bien',
      rendusAt: DateTime(2026, 1, 2, 3, 4),
      etudiantNom: 'Sara',
    );
    final copie = RenduModel.fromMap(r.toMap(), r.id);
    expect(copie.toMap(), r.toMap());
  });

  test('une fiche ancienne ou incomplète n\'ouvre aucun droit', () {
    // Ancien format : aucun rôle ni aucune validation n'en est déduit.
    final ancien = UserModel.fromMap({'role': 'scolarite', 'nom': 'X'});
    expect(ancien.compteValide, isFalse);
    expect(ancien.droits, isEmpty);
    expect(UserModel.fromMap({'statut': 'actif'}).compteValide, isTrue);
  });

  group('Promotion', () {
    test('codes et identifiants', () {
      final u = UserModel.fromMap({
        'roles': ['etudiant'],
        'filiere': 'RSS - Réseau Système Sécurité',
        'niveau': 'L2'
      });
      expect(Promo.de(u)!.id, 'RSS_L2');
      expect(Promo.depuisId('RSS_L2'), Promo.de(u));
      expect(
          Promo.de(UserModel.fromMap({
            'roles': ['etudiant']
          })),
          isNull);
      expect(Promo.depuisId('n\'importe quoi'), isNull);
    });
    test('les promotions viennent des filières de l\'établissement', () {
      final f = Filiere.fromMap({
        'nom': 'Réseaux',
        'niveaux': ['L1', 'L2']
      }, 'RSS');
      expect(f.promos.map((p) => p.id), ['RSS_L1', 'RSS_L2']);
    });
    test('l\'année universitaire commence en septembre', () {
      expect(Semestre.anneeUniversitaire(DateTime(2026, 8, 31)), '2025-2026');
      expect(Semestre.anneeUniversitaire(DateTime(2026, 9, 1)), '2026-2027');
    });
  });

  group('Emploi du temps', () {
    test('chevauchement', () {
      final a = seance('08:30', '10:00');
      expect(a.chevauche(seance('09:00', '11:00')), isTrue);
      expect(a.chevauche(seance('10:00', '11:00')), isFalse);
      expect(a.chevauche(seance('08:45', '09:00')), isTrue);
    });
    test('créneaux → semaine → créneaux, jours invalides ignorés', () {
      final semaine = SemaineType.depuisCreneaux([
        {'jour': 0, ...seance('10:15', '11:45').toMap()},
        {'jour': 0, ...seance('08:30', '10:00').toMap()},
        {'jour': 9, ...seance('08:30', '10:00').toMap()},
      ]);
      expect(semaine[0]!.map((s) => s.heure), ['08:30', '10:15']);
      expect(SemaineType.versCreneaux(semaine), hasLength(2));
    });
    test('séances passées : TD et TP de la matière, jamais le futur', () {
      final mercredi = DateTime(2026, 1, 14, 9);
      final semaine = {
        0: [seance('08:30', '10:00')],
        1: [seance('08:30', '10:00', type: 'Cours')],
        2: [seance('08:30', '10:00', type: 'TP'), seance('10:15', '11:45')],
        3: <Seance>[],
        4: [seance('08:30', '10:00', m: 'autre')],
      };
      final passees =
          SeanceDatee.passees(semaine, 'algo', mercredi, semaines: 2)
              .map((s) => s.date);
      expect(passees, [
        DateTime(2026, 1, 14, 8, 30),
        DateTime(2026, 1, 12, 8, 30),
        DateTime(2026, 1, 7, 10, 15),
        DateTime(2026, 1, 7, 8, 30),
        DateTime(2026, 1, 5, 8, 30),
      ]);
    });
    test('le week-end affiche le lundi', () {
      expect(const CalendrierUniversitaire().jourCourant(DateTime(2026, 1, 17)),
          0);
      expect(const CalendrierUniversitaire().jourCourant(DateTime(2026, 1, 16)),
          4);
    });
  });

  test('validation des champs', () {
    expect(Valider.note('12,5'), 12.5);
    expect(Valider.note(' 20 '), 20);
    for (final faux in ['', '-1', '20.1', 'abc', 'NaN']) {
      expect(Valider.note(faux), isNull, reason: faux);
    }
    expect(Valider.email('a@b.fr'), isNull);
    expect(Valider.email('a@b'), isNotNull);
    expect(Valider.requis('   '), isNotNull);
    expect(Valider.entier(1, 60)('0'), isNotNull);
    expect(Valider.motDePasse('12345'), isNotNull);
  });

  test('dates lisibles', () {
    final ref = DateTime(2026, 1, 15, 12);
    expect(dateMessage(DateTime(2026, 1, 15, 8, 5), ref), '08:05');
    expect(dateMessage(DateTime(2026, 1, 14, 23), ref), 'Hier');
    expect(dateMessage(DateTime(2026, 1, 12), ref), 'Lun');
    expect(ilYA(ref.subtract(const Duration(minutes: 5)), ref), 'Il y a 5 min');
  });

  test('nom de fichier retrouvé depuis l\'adresse', () {
    expect(
        DepotFichiers.nomFichier(
            'https://x/v0/b/b/o/rendus%2Fe%2F1765000000000_mon%20tp.pdf?alt=media'),
        'mon tp.pdf');
    expect(DepotFichiers.nomFichier(''), 'Fichier');
  });

  test('une écriture hors connexion rend la main', () async {
    final jamais = Future<void>.delayed(const Duration(seconds: 2));
    expect(await ecrire(jamais, delai: const Duration(milliseconds: 20)),
        Ecriture.enAttente);
    expect(await ecrire(Future.value()), Ecriture.confirmee);
    expect(
        ecrire(Future.error(
            FirebaseException(plugin: 'x', code: 'permission-denied'))),
        throwsA(isA<FirebaseException>()));
  });
}
