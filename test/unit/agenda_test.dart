import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/features/scolarite/etablissement/reglages_screens.dart'
    show fuseauxProposes;
import 'package:uni_track/models/calendrier_model.dart';
import 'package:uni_track/models/devoir_model.dart';
import 'package:uni_track/models/edt_model.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/rendu_model.dart';
import 'package:uni_track/models/seance.dart';
import 'package:uni_track/services/agenda.dart';
import 'package:uni_track/services/conflits_edt.dart';
import 'package:uni_track/services/ics_service.dart';
import 'package:uni_track/services/rappels_service.dart';

Seance _seance(String heure, String fin,
        {String matiereId = 'algo', String salle = 'Labo 1'}) =>
    Seance.fromMap({
      'heure': heure,
      'fin': fin,
      'matiere': 'Matière $matiereId',
      'matiereId': matiereId,
      'salle': salle,
      'type': 'TD',
    });

DevoirModel _devoir(String id, DateTime deadline) => DevoirModel.fromMap({
      'matiereId': 'algo',
      'enseignantId': 'prof',
      'promoId': 'RSS_L2',
      'titre': 'Devoir $id',
      'consigne': 'Lire, puis répondre ; rendre un PDF',
      'deadline': deadline,
    }, id);

MatiereModel _matiere(String id, String prof) => MatiereModel.fromMap({
      'nom': 'Matière $id',
      'enseignantId': prof,
      'enseignantNom': 'Prof $prof',
      'promoId': 'RSS_L2',
    }, id);

class _Systeme implements PlanificateurRappels {
  final actuels = <int, String>{};
  final journal = <String>[];
  @override
  bool get disponible => true;
  @override
  Future<void> initialiser(void Function(String) ouvrir) async {}
  @override
  Future<bool> demanderAutorisation() async => true;
  @override
  Future<Map<int, String>> programmes() async => {...actuels};
  @override
  Future<void> programmer(Rappel r) async {
    journal.add('+${r.route}');
    actuels[r.id] = r.charge;
  }

  @override
  Future<void> annuler(int id) async {
    journal.add('-');
    actuels.remove(id);
  }
}

void main() {
  const nouakchott = CalendrierUniversitaire();
  // Un lundi.
  final lundi = DateTime.utc(2026, 10, 5);

  test('chaque fuseau proposé est connu et gardé tel quel', () {
    for (final f in [...fuseauxProposes, 'Africa/Nouakchott']) {
      expect(CalendrierUniversitaire.fromMap({'fuseau': f}).fuseau, f);
    }
    // Sans réglage : le même repli que le serveur, à l'heure de Nouakchott.
    final repli = CalendrierUniversitaire.fromMap(const {});
    expect(repli.fuseau, 'Africa/Nouakchott');
    expect(repli.aHeureLocale(DateTime.utc(2026, 12, 24, 8)).hour, 8);
  });

  group('Aujourd\'hui', () {
    final semaine = {
      0: [_seance('08:30', '10:00'), _seance('10:00', '12:00')],
      2: [_seance('14:00', '16:00')],
    };
    test('séance en cours, puis la suivante, puis la semaine d\'après', () {
      SeancePrevue? a(int jour, int h, [int m = 0]) => Agenda.prochaine(
          semaine, DateTime.utc(2026, 10, jour, h, m), nouakchott);
      expect(a(5, 7)!.debut.toUtc(), DateTime.utc(2026, 10, 5, 8, 30));
      expect(a(5, 9)!.enCours(DateTime.utc(2026, 10, 5, 9)), isTrue);
      // 10 h pile : la première est finie, la deuxième commence.
      expect(a(5, 10)!.debut.toUtc(), DateTime.utc(2026, 10, 5, 10));
      expect(a(5, 12)!.debut.toUtc(), DateTime.utc(2026, 10, 7, 14));
      expect(a(7, 16)!.debut.toUtc(), DateTime.utc(2026, 10, 12, 8, 30));
      expect(Agenda.prochaine(const {}, lundi, nouakchott), isNull);
    });

    test('changement d\'heure : la séance garde son heure murale', () {
      // Nuit du 24 au 25 octobre 2026 en Europe.
      final s = Agenda.prochaine(semaine, DateTime.utc(2026, 10, 23, 20),
          const CalendrierUniversitaire(fuseau: 'Europe/Paris'))!;
      expect((s.debut.day, s.debut.hour, s.debut.minute), (26, 8, 30));
    });

    test('devoirs : sans les rendus, urgent d\'abord, retards récents gardés',
        () {
      final devoirs = [
        _devoir('loin', DateTime.utc(2026, 10, 20)),
        _devoir('fait', DateTime.utc(2026, 10, 6)),
        _devoir('retard', DateTime.utc(2026, 10, 1)),
        _devoir('vieux', DateTime.utc(2026, 9, 1)),
        _devoir('pres', DateTime.utc(2026, 10, 6)),
      ];
      final rendus = [
        RenduModel.fromMap(
            {'devoirId': 'fait', 'etudiantId': 'e', 'statut': 'rendu'},
            'fait_e')
      ];
      expect(Agenda.aRendre(devoirs, rendus, lundi).map((d) => d.id),
          ['retard', 'pres', 'loin']);
      expect(
          Agenda.echeances(devoirs, DateTime.utc(2026, 10, 6), nouakchott)
              .map((d) => d.id),
          containsAll(['fait', 'pres']));
    });
  });

  group('Suspension des cours et séances à date unique', () {
    final calendrier = CalendrierUniversitaire.fromMap({
      'feries': [
        {'date': '2026-10-12', 'nom': 'Férié'}
      ],
      'suspensions': [
        {'du': '2026-10-19', 'au': '2026-10-25', 'nom': 'Examens'}
      ],
    });
    final speciale = Seance.fromMap({
      ..._seance('14:00', '16:00').toMap(),
      'date': '2026-10-19',
    });
    final semaine = {
      0: [_seance('08:30', '10:00'), speciale],
    };
    List<String> le(int jour) => [
          for (final s in Agenda.seances(
              semaine, DateTime.utc(2026, 10, jour), calendrier))
            s.seance.heure,
        ];

    test('la même règle sert à la journée et à la prochaine séance', () {
      expect(le(5), ['08:30']);
      expect(le(12), isEmpty, reason: 'férié');
      expect(le(19), ['14:00'], reason: 'seule la séance datée a lieu');
      expect(le(26), ['08:30']);
      final suivante =
          Agenda.prochaine(semaine, DateTime.utc(2026, 10, 5, 12), calendrier)!;
      expect((suivante.debut.day, suivante.debut.hour), (19, 14));
      expect(calendrier.fermeture(DateTime(2026, 10, 25)), 'Examens');
      expect(CalendrierUniversitaire.fromMap(calendrier.toMap()).toMap(),
          calendrier.toMap());
    });

    test('export : occurrences retirées, séance datée sans répétition', () {
      final ics =
          IcsService.generer(maintenant: lundi, calendrier: calendrier, edts: {
        'RSS_L2': EdtModel.fromMap(
            {'creneaux': SemaineType.versCreneaux(semaine)}, 'RSS_L2'),
      }).replaceAll('\r\n ', '');
      expect('EXDATE'.allMatches(ics), hasLength(2));
      expect(ics, contains(':20261012T083000'));
      expect(ics, contains(':20261019T083000'));
      expect('RRULE'.allMatches(ics), hasLength(1));
      expect(ics, contains('DTSTART;TZID=Africa/Nouakchott:20261019T140000'));
    });

    test('conflits : une date suspendue ne gêne pas le cours hebdomadaire', () {
      final hebdo = _seance('14:00', '16:00');
      expect(speciale.chevauche(hebdo), isTrue);
      expect(speciale.chevauche(hebdo, calendrier), isFalse);
      expect(
          speciale.chevauche(
              Seance.fromMap({...speciale.toMap(), 'date': '2026-10-26'})),
          isFalse);
    });

    test('une séance exceptionnelle passée quitte la semaine affichée', () {
      expect(
          SemaineType.aVenir(semaine, DateTime(2026, 10, 19))[0], hasLength(2));
      expect(
          SemaineType.aVenir(semaine, DateTime(2026, 10, 20))[0], hasLength(1));
    });
  });

  group('Conflits de planning', () {
    final matieres = [
      _matiere('algo', 'nadia'),
      _matiere('maths', 'nadia'),
      _matiere('reseau', 'omar'),
      _matiere('libre', ''),
    ];
    List<TypeConflit> types(Map<String, Semaine> s) =>
        [for (final c in detecterConflits(s, matieres)) c.type];

    test('même salle, à la casse et aux espaces près', () {
      final c = detecterConflits({
        'RSS_L2': {
          0: [_seance('08:30', '10:00', salle: 'Labo 1')]
        },
        'DSI_L1': {
          0: [
            _seance('09:00', '10:30', matiereId: 'reseau', salle: ' labo  1 ')
          ]
        },
      }, matieres);
      expect(c.single.type, TypeConflit.salle);
      expect(c.single.concerne('DSI_L1'), isTrue);
      expect(c.single.concerne('RSS_L1'), isFalse);
    });

    test('même enseignant dans deux promotions', () {
      expect(
          types({
            'RSS_L2': {
              0: [_seance('08:30', '10:00', salle: 'A')]
            },
            'DSI_L1': {
              0: [
                _seance('09:00', '10:30', matiereId: 'maths', salle: 'B'),
              ]
            },
          }),
          [TypeConflit.enseignant]);
    });

    test('une promotion à deux endroits', () {
      expect(
          types({
            'RSS_L2': {
              0: [
                _seance('08:30', '12:00', salle: 'A'),
                _seance('09:00', '10:00', matiereId: 'reseau', salle: 'B'),
                _seance('11:00', '12:00', matiereId: 'reseau', salle: 'B'),
              ]
            },
          }),
          [TypeConflit.promotion, TypeConflit.promotion]);
    });

    test('aucun conflit : séances qui se suivent, autre jour, salle vide', () {
      expect(
          types({
            'RSS_L2': {
              0: [
                _seance('08:30', '10:00'),
                _seance('10:00', '12:00'),
              ],
              1: [_seance('08:30', '10:00', matiereId: 'libre', salle: '')],
            },
            'DSI_L1': {
              1: [_seance('08:30', '10:00', matiereId: 'libre', salle: '')],
              2: [_seance('08:30', '10:00')],
            },
          }),
          isEmpty);
    });
  });

  group('Export calendrier', () {
    EdtModel edt(int version, {String salle = 'Labo 1; aile, B'}) =>
        EdtModel.fromMap({
          'version': version,
          'creneaux': [
            {'jour': 0, ..._seance('08:30', '10:00', salle: salle).toMap()},
          ],
        }, 'RSS_L2');
    String exporter({
      int version = 1,
      DateTime? le,
      String fuseau = 'Africa/Algiers',
      List<DevoirModel> devoirs = const [],
    }) =>
        IcsService.generer(
          maintenant: le ?? lundi,
          edts: {'RSS_L2': edt(version)},
          devoirs: devoirs,
          nomsMatieres: const {'algo': 'الخوارزميات والبرمجة المتقدمة'},
          calendrier: CalendrierUniversitaire(fuseau: fuseau),
        );
    List<String> lignes(String ics) =>
        ics.replaceAll('\r\n ', '').split('\r\n');
    String ligne(String ics, String debut) =>
        lignes(ics).firstWhere((l) => l.startsWith(debut));

    test('structure, repliage à 75 octets et fins de ligne CRLF', () {
      final ics = exporter(devoirs: [_devoir('d1', DateTime.utc(2026, 10, 9))]);
      expect(ics.replaceAll('\r\n', '').contains('\n'), isFalse);
      for (final l in ics.split('\r\n')) {
        expect(utf8.encode(l).length, lessThanOrEqualTo(75), reason: l);
      }
      for (final bloc in ['VCALENDAR', 'VEVENT', 'VTIMEZONE', 'STANDARD']) {
        final l = lignes(ics);
        expect(l.where((x) => x == 'BEGIN:$bloc').length,
            l.where((x) => x == 'END:$bloc').length);
      }
      expect(ligne(ics, 'LOCATION'), r'LOCATION:Labo 1\; aile\, B');
    });

    test('identifiant stable, version croissante', () {
      final a = exporter(), b = exporter(version: 2, le: DateTime(2026, 11, 3));
      expect(ligne(a, 'UID'), ligne(b, 'UID'));
      expect(ligne(a, 'SEQUENCE'), 'SEQUENCE:1');
      expect(ligne(b, 'SEQUENCE'), 'SEQUENCE:2');
    });

    test('heure murale dans le fuseau de l\'établissement, fin de semestre',
        () {
      final ics = exporter();
      expect(ligne(ics, 'DTSTART;'),
          'DTSTART;TZID=Africa/Algiers:20261005T083000');
      expect(ligne(ics, 'TZOFFSETTO'), 'TZOFFSETTO:+0100');
      // 31 janvier, 23:59:59 à Alger.
      expect(ligne(ics, 'RRULE'), 'RRULE:FREQ=WEEKLY;UNTIL=20270131T225959Z');
    });

    test('un fuseau à heure d\'été contient le changement d\'octobre', () {
      final l = lignes(exporter(fuseau: 'Europe/Paris'));
      expect(l, contains('BEGIN:DAYLIGHT'));
      final i = l.indexOf('DTSTART:20261025T030000');
      expect(i, isNonNegative);
      expect(l.sublist(i, i + 3), [
        'DTSTART:20261025T030000',
        'TZOFFSETFROM:+0200',
        'TZOFFSETTO:+0100',
      ]);
    });

    test('une échéance est un instant UTC', () {
      final ics = IcsService.generer(
          maintenant: lundi,
          devoirs: [_devoir('d1', DateTime.utc(2026, 10, 9, 22))]);
      expect(ligne(ics, 'DTSTART'), 'DTSTART:20261009T220000Z');
      expect(ligne(ics, 'UID'), 'UID:devoir-d1@unitrack');
      expect(ics, isNot(contains('VTIMEZONE')));
    });

    test('fin de semestre, été compris', () {
      const c = CalendrierUniversitaire();
      expect(c.finSemestre(DateTime(2026, 10)), DateTime(2027, 1, 31));
      expect(c.finSemestre(DateTime(2027, 1, 9)), DateTime(2027, 1, 31));
      expect(c.finSemestre(DateTime(2027, 3)), DateTime(2027, 6, 30));
    });
  });

  group('Rappels du téléphone', () {
    List<Rappel> pour(List<DevoirModel> d, [DateTime? a]) =>
        rappelsPour(d, a ?? lundi,
            titre: (d) => d.titre, texte: (d, h) => '$h h');

    test('24 h et 2 h avant, jamais dans le passé', () {
      expect(
          pour([_devoir('a', DateTime.utc(2026, 10, 7, 12))])
              .map((r) => r.date),
          [DateTime.utc(2026, 10, 6, 12), DateTime.utc(2026, 10, 7, 10)]);
      expect(
          pour([_devoir('a', DateTime.utc(2026, 10, 5, 12))])
              .map((r) => r.date),
          [DateTime.utc(2026, 10, 5, 10)]);
      expect(pour([_devoir('a', DateTime.utc(2026, 10, 5, 1))]), isEmpty);
    });

    test('iOS garde 64 rappels : les plus proches sont choisis', () {
      final r = pour([
        for (var i = 40; i > 0; i--) _devoir('$i', DateTime(2026, 10, 7 + i)),
      ]);
      expect(r, hasLength(60));
      expect(r.first.route, '/etudiant/devoirs/1/rendu');
    });

    test('rendu, échéance modifiée et déconnexion annulent les rappels',
        () async {
      final systeme = _Systeme();
      final a = _devoir('a', DateTime.utc(2026, 10, 7)),
          b = _devoir('b', DateTime.utc(2026, 10, 8));
      await synchroniserRappels(systeme, pour([a, b]));
      expect(systeme.actuels, hasLength(4));
      systeme.journal.clear();

      await synchroniserRappels(systeme, pour([a, b]));
      expect(systeme.journal, isEmpty, reason: 'rien à refaire');

      await synchroniserRappels(systeme, pour([b]));
      expect(systeme.actuels, hasLength(2), reason: 'a est rendu');

      final deplace = pour([_devoir('b', DateTime.utc(2026, 10, 9))]);
      await synchroniserRappels(systeme, deplace);
      expect(systeme.actuels.values,
          unorderedEquals(deplace.map((r) => r.charge)));

      await synchroniserRappels(systeme, const []);
      expect(systeme.actuels, isEmpty, reason: 'déconnexion');
    });

    test('un rappel n\'ouvre que la page d\'un devoir', () {
      final r = pour([_devoir('a', DateTime.utc(2026, 10, 7))]).first;
      expect(Rappel.routeDe(r.charge), '/etudiant/devoirs/a/rendu');
      expect(Rappel.routeDe('/scolarite/config|1|x|y'), isNull);
      expect(Rappel.routeDe(null), isNull);
    });
  });
}
