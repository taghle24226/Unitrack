import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/models/matiere_model.dart';
import 'package:uni_track/models/seance.dart';
import 'package:uni_track/features/charge/domain/charge_enseignants.dart';

void main() {
  MatiereModel matiere(String id, String prof, [String promo = 'RSS_L2']) =>
      MatiereModel.fromMap({
        'nom': id,
        'enseignantId': prof,
        'enseignantNom': 'Prof $prof',
        'promoId': promo,
      }, id);
  Seance seance(String matiere, String debut, String fin) => Seance(
      heure: debut,
      fin: fin,
      matiere: matiere,
      salle: '',
      type: 'Cours',
      colorIdx: 0,
      matiereId: matiere);

  test('heures réelles, cours commun compté une fois', () {
    final l = chargesEnseignants({
      'RSS_L2': {
        0: [seance('algo', '08:30', '10:00'), seance('bdd', '10:00', '11:00')],
      },
      'DSI_L2': {
        0: [seance('algo2', '08:30', '10:30')],
        2: [seance('algo2', '14:00', '15:00')],
      },
    }, [
      matiere('algo', 'p1'),
      matiere('algo2', 'p1', 'DSI_L2'),
      matiere('bdd', 'p2'),
      matiere('orpheline', ''),
    ], {
      'p1': 'Nadia',
      'p3': 'Sans cours'
    });
    expect([for (final c in l) (c.nom, c.minutes)],
        [('Nadia', 180), ('Prof p2', 60), ('Sans cours', 0)]);
    expect(l.first.promos, {'RSS_L2', 'DSI_L2'});
    expect(l.first.jours, 2);
  });

  test('durée lisible', () {
    expect(dureeTexte(0), '0 h');
    expect(dureeTexte(360), '6 h');
    expect(dureeTexte(545), '9 h 05');
  });
}
