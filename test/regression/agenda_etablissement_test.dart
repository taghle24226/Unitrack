import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/models/devoir_model.dart';
import 'package:uni_track/models/edt_model.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/seance.dart';
import 'package:uni_track/services/conflits_edt.dart';
import 'package:uni_track/services/ics_service.dart';

/// Défauts reproduits sur la révision 4aa599b avant leur correction.
void main() {
  Map<String, dynamic> creneau(int jour, String heure, String fin) => {
        'id': 's1',
        'jour': jour,
        'heure': heure,
        'fin': fin,
        'matiere': 'Réseaux',
        'matiereId': 'reseaux',
        'salle': 'Labo 1',
        'type': 'TP',
      };
  EdtModel edt(Map<String, dynamic> c) => EdtModel.fromMap({
        'version': 1,
        'creneaux': [c],
      }, 'RSS_L2');
  final lundi = DateTime(2026, 10, 5);
  String uid(String ics) =>
      ics.split('\r\n').firstWhere((l) => l.startsWith('UID:'));

  test('une échéance n\'a pas de DTEND : RFC 5545 l\'exige après DTSTART', () {
    final ics = IcsService.generer(maintenant: lundi, devoirs: [
      DevoirModel.fromMap(
          {'titre': 'TP', 'consigne': 'x', 'deadline': DateTime.utc(2026, 10)},
          'd1'),
    ]);
    expect(ics, contains('DTSTART:'));
    expect(ics, isNot(contains('DTEND')));
  });

  test('une séance déplacée garde son identifiant de calendrier', () {
    String de(Map<String, dynamic> c) =>
        uid(IcsService.generer(maintenant: lundi, edts: {'RSS_L2': edt(c)}));
    expect(de(creneau(0, '08:00', '10:00')), de(creneau(2, '14:00', '16:00')));
  });

  test('une séance du samedi n\'est pas perdue', () {
    final semaine = SemaineType.depuisCreneaux([creneau(5, '08:00', '10:00')]);
    expect(semaine[5], hasLength(1));
  });

  test('un conflit de salle le samedi est signalé', () {
    final s = SemaineType.depuisCreneaux([creneau(5, '08:00', '10:00')]);
    final conflits = detecterConflits({
      'RSS_L2': {
        5: s[5] ?? [Seance.fromMap(creneau(5, '08:00', '10:00'))]
      },
      'DSI_L1': {
        5: [Seance.fromMap(creneau(5, '09:00', '11:00'))]
      },
    }, const <MatiereModel>[]);
    expect(conflits, isNotEmpty);
  });
}
