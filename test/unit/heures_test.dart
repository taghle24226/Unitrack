import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uni_track/features/charge/domain/bilan_heures.dart';
import 'package:uni_track/models/calendrier_model.dart';
import 'package:uni_track/models/fiche.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/seance.dart';
import 'package:uni_track/services/agenda.dart';
import 'package:uni_track/services/conflits_edt.dart';

void main() {
  test('séances tenues : mêmes résultats que le serveur', () {
    final v = jsonDecode(File('test/donnees/horaires.json').readAsStringSync())
        as Map<String, dynamic>;
    final semaine = SemaineType.depuisCreneaux(
        [for (final c in v['creneaux'] as List) Map.from(c as Map)]);
    for (final c in v['cas'] as List) {
      final cal = CalendrierUniversitaire.fromMap(
          {...v['calendrier'] as Map, 'fuseau': c['fuseau']});
      final j = DateTime.parse(c['jour'] as String);
      expect([
        for (final s in Agenda.seances(
            semaine, tz.TZDateTime(cal.lieu, j.year, j.month, j.day), cal))
          [s.seance.id, s.debut.toUtc().toIso8601String()],
      ], c['seances'], reason: '${c['jour']}');
    }
  });

  final cal = CalendrierUniversitaire.fromMap({
    'feries': [
      {'date': '2026-11-09', 'nom': 'Fête'},
    ],
  });
  MatiereModel matiere(String id, String prof, String promo) =>
      MatiereModel.fromMap({
        'nom': id,
        'enseignantId': prof,
        'enseignantNom': prof,
        'promoId': promo
      }, id);
  Seance cours(String id, String debut, String fin, {String date = ''}) =>
      Seance(
          heure: debut,
          fin: fin,
          matiere: id,
          salle: 'A',
          type: 'Cours',
          colorIdx: 0,
          matiereId: id,
          id: 's-$id',
          date: date);
  Fiche heure(String promo, String jour, String statut,
      {int minutes = 120, String nature = 'cours', bool valide = false}) {
    final d = DateTime.parse('${jour}T08:00:00Z');
    return Fiche('${jour}_${promo}_s-${promo == 'A' ? 'algo' : 'algo2'}', {
      'uid': 'p',
      'statut': statut,
      'nature': nature,
      'minutes': minutes,
      'valide': valide,
      'date': jour,
      'debut': Timestamp.fromDate(d),
      'fin': Timestamp.fromDate(d.add(const Duration(hours: 2))),
    });
  }

  BilanHeures bilan({List<Fiche> heures = const [], Fiche? obligation}) =>
      BilanHeures.calculer(
        uid: 'p',
        // Lundi 8 h – 10 h, deux promotions réunies ; un samedi exceptionnel.
        semaines: {
          'A': {
            0: [cours('algo', '08:00', '10:00')],
            5: [cours('algo', '08:00', '09:00', date: '2026-11-14')],
          },
          'B': {
            0: [cours('algo2', '08:00', '10:00')],
          },
        },
        matieres: [matiere('algo', 'p', 'A'), matiere('algo2', 'p', 'B')],
        calendrier: cal,
        du: cal.jour(DateTime.utc(2026, 11)),
        au: cal.jour(DateTime.utc(2026, 12)),
        maintenant: DateTime.utc(2026, 11, 17),
        heures: heures,
        obligation: obligation,
      );

  group('bilan des heures', () {
    test('planifié, assuré, annulé et non déclaré restent séparés', () {
      // Lundis 2, 16, 23, 30 (le 9 est férié), plus le samedi 14.
      final vide = bilan();
      expect(vide.planifiees, 4 * 120 + 60);
      expect((vide.assurees, vide.annulees), (0, 0));
      expect(vide.nonDeclarees, 2 * 120 + 60);
      expect(vide.contrat, isNull);
      expect(vide.statut, '');

      final b = bilan(heures: [
        // Un cours commun déclaré dans ses deux promotions compte une fois.
        heure('A', '2026-11-02', 'assuree', valide: true),
        heure('B', '2026-11-02', 'assuree'),
        heure('A', '2026-11-16', 'annulee'),
        heure('B', '2026-11-16', 'annulee'),
      ], obligation: const Fiche('p', {'statut': 'vacataire'}));
      expect((b.planifiees, b.assurees, b.annulees), (540, 120, 120));
      expect(b.nonDeclarees, 60);
      expect(b.aValider, 3);
      expect((b.contrat, b.statut), (null, 'vacataire'));
    });
    test('une durée corrigée remplace le planning ; vacations à part', () {
      final b = bilan(heures: [
        heure('A', '2026-11-02', 'assuree', minutes: 90),
        heure('B', '2026-11-16', 'assuree', nature: 'vacation'),
      ]);
      expect((b.assurees, b.vacations), (90, 120));
    });
    test('hors semestre, la semaine type ne produit pas d\'heures', () {
      final ete = BilanHeures.calculer(
          uid: 'p',
          semaines: {
            'A': {
              0: [cours('algo', '08:00', '10:00')],
            },
          },
          matieres: [matiere('algo', 'p', 'A')],
          calendrier: cal,
          du: cal.jour(DateTime.utc(2027, 7)),
          au: cal.jour(DateTime.utc(2027, 8)),
          maintenant: DateTime.utc(2027, 7, 5));
      expect(ete.planifiees, 0);
    });
  });

  test('groupes : deux TD simultanés ne sont pas un conflit', () {
    Seance td(String id, String groupe, String salle) => Seance(
        heure: '08:00',
        fin: '10:00',
        matiere: id,
        salle: salle,
        type: 'TD',
        colorIdx: 0,
        id: id,
        groupe: groupe);
    List<TypeConflit> types(Seance a, Seance b) => [
          for (final c in detecterConflits({
            'P': {
              0: [a, b]
            }
          }, const []))
            c.type
        ];
    expect(types(td('a', 'TD1', 'S1'), td('b', 'TD2', 'S2')), isEmpty);
    expect(types(td('a', 'TD1', 'S1'), td('b', 'td1', 'S2')),
        [TypeConflit.promotion]);
    expect(types(td('a', '', 'S1'), td('b', 'TD2', 'S2')),
        [TypeConflit.promotion]);
    expect(Seance.fromMap(td('a', 'TD1', 'S').toMap()).groupe, 'TD1');
  });

  test('publier un planning signale les examens gênés', () {
    Fiche examen(String debut, {String promo = 'P', String salle = 'Z'}) {
      final d = DateTime.parse(debut);
      return Fiche(debut, {
        'debut': Timestamp.fromDate(d),
        'fin': Timestamp.fromDate(d.add(const Duration(hours: 2))),
        'promoId': promo,
        'salle': salle,
      });
    }

    final semaine = {
      0: [cours('algo', '08:00', '10:00')],
    };
    List<String> genes(List<Fiche> l) => [
          for (final e
              in examensGenes('P', semaine, l, cal, DateTime.utc(2026, 11, 1)))
            e.id,
        ];
    expect(
        genes([
          examen('2026-11-16T09:00:00Z'),
          examen('2026-11-16T10:00:00Z'), // le cours finit à l'heure pile
          examen('2026-11-09T09:00:00Z'), // férié : pas de cours
          examen('2026-11-23T09:00:00Z', promo: 'Q', salle: ' a'),
          examen('2026-11-30T09:00:00Z', promo: 'Q'),
          examen('2026-10-26T09:00:00Z'), // passé
        ]),
        ['2026-11-16T09:00:00Z', '2026-11-23T09:00:00Z']);
  });
}
