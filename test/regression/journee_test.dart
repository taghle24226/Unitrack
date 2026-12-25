import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/widgets/edt_widgets.dart';

import '../aide.dart';

/// Page « Aujourd'hui » : elle suit l'horloge et le calendrier de
/// l'établissement, jamais le réglage du téléphone.
Future<AppTest> _journee(
  WidgetTester tester, {
  required DateTime maintenant,
  String fuseau = 'Africa/Nouakchott',
  Map<String, String> feries = const {},
  List<int> joursOuvres = const [0, 1, 2, 3, 4],
  DateTime? echeance,
  List<Map<String, Object?>>? creneaux,
  Map<String, Object?>? rendu,
}) async {
  final db = await baseDemo();
  final calendrier = etablissementDemo('', '')['calendrier']! as Map;
  await db.racine.doc('institutions/$uniA').update({
    'calendrier': {
      ...calendrier,
      'fuseau': fuseau,
      'joursOuvres': joursOuvres,
      'feries': [
        for (final f in feries.entries) {'date': f.key, 'nom': f.value},
      ],
    },
  });
  if (creneaux != null) {
    await db.doc('edt/RSS_L2').update({'creneaux': creneaux});
  }
  if (echeance != null) {
    await db
        .doc('devoirs/tp1')
        .update({'deadline': Timestamp.fromDate(echeance)});
  }
  if (rendu != null) {
    await db.doc('rendus/tp1_etu').set({
      'devoirId': 'tp1',
      'etudiantId': 'etu',
      'texte': 'Ma copie',
      'rendusAt':
          Timestamp.fromDate(maintenant.subtract(const Duration(hours: 3))),
      'horodatage': 'serveur',
      'enseignantId': 'prof',
      'matiereId': 'algo',
      'etudiantNom': 'Sara Benali',
      'devoirTitre': 'TP Tri rapide',
      ...rendu,
    });
  }
  final app = await AppTest.lancer(tester,
      uid: 'etu',
      db: db,
      overrides: [horlogeProvider.overrideWithValue(() => maintenant)]);
  await app.ouvrir('/etudiant/aujourdhui');
  return app;
}

/// Le devoir figure dans « Échéances du jour », donc avant « À préparer ».
bool _echeanceDuJour(WidgetTester tester) {
  final devoir = find.text('TP Tri rapide');
  final suite = find.text('À préparer');
  return devoir.evaluate().isNotEmpty &&
      (suite.evaluate().isEmpty ||
          tester.getTopLeft(devoir.first).dy < tester.getTopLeft(suite).dy);
}

void main() {
  testWidgets('un cours hebdomadaire ne réapparaît pas un jour férié',
      (tester) async {
    // Vendredi 25 décembre 2026.
    await _journee(tester,
        maintenant: DateTime.utc(2026, 12, 25, 7),
        feries: {'2026-12-25': 'Jour férié'});
    expect(find.byType(CarteSeance), findsNothing);
    expect(find.text('Jour férié'), findsOneWidget,
        reason: 'le motif est affiché');
  });

  testWidgets('Demain suit la même règle', (tester) async {
    final app = await _journee(tester,
        maintenant: DateTime.utc(2026, 12, 24, 7),
        feries: {'2026-12-25': 'Jour férié'});
    expect(find.byType(CarteSeance), findsOneWidget);
    await app.toucher(find.byTooltip('Jour suivant'));
    expect(find.byType(CarteSeance), findsNothing);
  });

  testWidgets('une séance exceptionnelle a lieu même un jour férié',
      (tester) async {
    await _journee(tester, maintenant: DateTime.utc(2026, 12, 25, 7), feries: {
      '2026-12-25': 'Jour férié'
    }, creneaux: [
      for (final date in ['2026-12-25', '2027-01-01'])
        {
          'jour': 4, 'heure': '09:00', 'fin': '10:00', 'matiere': date, //
          'matiereId': '', 'salle': 'A', 'type': 'Cours', 'date': date,
        },
    ]);
    expect(find.text('2026-12-25'), findsOneWidget);
    expect(find.text('2027-01-01'), findsNothing);
  });

  testWidgets('un samedi travaillé montre ses séances', (tester) async {
    await _journee(tester,
        maintenant: DateTime.utc(2026, 12, 26, 7),
        joursOuvres: [
          0,
          1,
          5
        ],
        creneaux: [
          {
            'jour': 5, 'heure': '09:00', 'fin': '10:00', 'matiere': 'Samedi', //
            'matiereId': '', 'salle': 'A', 'type': 'Cours',
          },
        ]);
    expect(find.byType(CarteSeance), findsOneWidget);
  });

  group('échéance placée le jour de l\'établissement', () {
    testWidgets('23 h 30 à Nouakchott, téléphone à Paris', (tester) async {
      // À lancer aussi avec TZ=Europe/Paris : 0 h 30 le 25 sur le téléphone.
      await _journee(tester,
          maintenant: DateTime.utc(2026, 12, 24, 23, 10).toLocal(),
          echeance: DateTime.utc(2026, 12, 24, 23, 30));
      expect(find.text('avant 23:30'), findsOneWidget);
      expect(_echeanceDuJour(tester), isTrue);
    });

    testWidgets('minuit et fin d\'année, établissement très en avance',
        (tester) async {
      // À Auckland (+13), le 1er janvier a commencé.
      await _journee(tester,
          fuseau: 'Pacific/Auckland',
          maintenant: DateTime.utc(2026, 12, 31, 11, 30),
          echeance: DateTime.utc(2027, 1, 1, 10, 59));
      expect(find.text('Vendredi 1 janv.'), findsOneWidget);
      expect(find.text('avant 23:59'), findsOneWidget);
    });

    testWidgets('minuit pile appartient au lendemain', (tester) async {
      await _journee(tester,
          fuseau: 'Pacific/Auckland',
          maintenant: DateTime.utc(2026, 12, 30, 20),
          echeance: DateTime.utc(2026, 12, 31, 11));
      expect(_echeanceDuJour(tester), isFalse);
    });

    testWidgets('changer d\'établissement change le jour', (tester) async {
      final app = await _journee(tester,
          maintenant: DateTime.utc(2026, 12, 24, 12),
          echeance: DateTime.utc(2026, 12, 24, 23, 30));
      expect(find.text('Jeudi 24 déc.'), findsWidgets);
      await app.db.racine.doc('institutions/$uniA').update({
        'calendrier': {
          ...etablissementDemo('', '')['calendrier']! as Map<String, Object?>,
          'fuseau': 'Pacific/Auckland',
        },
      });
      await app.stabiliser();
      expect(find.text('Vendredi 25 déc.'), findsWidgets);
      expect(find.text('avant 12:30'), findsOneWidget);
    });
  });

  group('état d\'un travail le jour de son échéance', () {
    final maintenant = DateTime.utc(2026, 12, 24, 12);
    final echeance = DateTime.utc(2026, 12, 24, 18);

    testWidgets('retourné par l\'enseignant : à reprendre, puis redéposé',
        (tester) async {
      final app = await _journee(tester,
          maintenant: maintenant,
          echeance: echeance,
          rendu: {
            'statut': 'aReprendre',
            'feedback': 'Corrige la fin',
            'corrigeAt': Timestamp.fromDate(maintenant),
          });
      expect(find.text('Déposé'), findsNothing);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      expect(find.textContaining('À reprendre'), findsOneWidget);
      await app.db.doc('rendus/tp1_etu').update({'statut': 'rendu'});
      await app.stabiliser();
      expect(find.text('Déposé'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });

    testWidgets('reçu en retard et corrigé restent distingués', (tester) async {
      final app = await _journee(tester,
          maintenant: DateTime.utc(2026, 12, 24, 22),
          echeance: echeance,
          rendu: {
            'statut': 'rendu',
            'rendusAt': Timestamp.fromDate(DateTime.utc(2026, 12, 24, 19)),
          });
      expect(find.text('Reçu en retard'), findsOneWidget);
      await app.db.doc('rendus/tp1_etu').update({'statut': 'corrige'});
      await app.stabiliser();
      expect(find.text('Corrigé'), findsOneWidget);
    });

    testWidgets('sans heure du serveur : envoi en attente', (tester) async {
      await _journee(tester,
          maintenant: maintenant,
          echeance: echeance,
          rendu: {'statut': 'rendu', 'rendusAt': null});
      expect(find.text('Envoi en attente'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
    });
  });
}
