import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/widgets/liste_donnees.dart';
import 'package:uni_track/core/widgets/logo.dart';

import '../aide.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Map<String, Object?> _examen(String matiere, int jours,
        {bool visible = true, bool annule = false, String promo = 'RSS_L2'}) =>
    {
      'matiereId': 'algo',
      'matiere': matiere,
      'promoId': promo,
      'session': 'rattrapage',
      'debut': dans(jours),
      'fin': Timestamp.fromDate(
          dans(jours).toDate().add(const Duration(hours: 2))),
      'salle': 'Labo 1',
      'surveillantId': 'prof',
      'surveillant': 'Nadia Morel',
      'visible': visible,
      'annule': annule,
    };

void main() {
  testWidgets('étudiant : ses examens à venir, ni brouillon ni autre promotion',
      (tester) async {
    final db = await baseDemo();
    await db.doc('examens/a').set(_examen('Examen visible', 5));
    await db.doc('examens/b').set(_examen('Brouillon', 6, visible: false));
    await db.doc('examens/c').set(_examen('Autre promo', 6, promo: 'DSI_L1'));
    await db.doc('examens/d').set(_examen('Passé', -6));
    await db.doc('examens/e').set(_examen('Retiré', 7, annule: true));
    final app = await AppTest.lancer(tester, uid: 'etu', db: db);
    await app.ouvrir(AppRoutes.edt);
    expect(find.text('Examen visible'), findsOneWidget);
    expect(find.text('Rattrapage'), findsOneWidget);
    expect(find.text('Annulé'), findsOneWidget);
    for (final absent in ['Brouillon', 'Autre promo', 'Passé']) {
      expect(find.text(absent), findsNothing);
    }
    // Le jour venu, il est aussi dans « Aujourd'hui ».
    await app.ouvrir(AppRoutes.aujourdhui);
    expect(find.text('Examen visible'), findsNothing);
    for (var i = 0; i < 5; i++) {
      await app.toucher(find.byTooltip('Jour suivant'));
    }
    expect(find.text('Examen visible'), findsOneWidget);
  });

  testWidgets('scolarité : conflits et avertissements avant l\'envoi',
      (tester) async {
    final db = await baseDemo();
    await db.doc('examens/a').set(_examen('Algorithmique', 5));
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    app.serveur.repondre = (action, _) => action == 'examen.verifier'
        ? {
            'conflits': [
              {
                'type': 'surveillant-cours',
                'libelle': 'Réseaux',
                'debut': '2026-01-05T08:00:00.000Z',
                'fin': '2026-01-05T10:00:00.000Z',
              },
            ],
            'avertissements': [
              {'type': 'places', 'places': 20, 'effectif': 30},
            ],
          }
        : null;
    await app.ouvrir(AppRoutes.examens);
    await app.toucher(find.text('Algorithmique'));
    await app.toucher(find.text('Enregistrer'));
    expect(find.text('1 conflit détecté'), findsOneWidget);
    expect(
        find.textContaining('Le surveillant enseigne Réseaux (08:00 – 10:00)'),
        findsOneWidget);
    expect(find.textContaining('30 étudiants pour 20 places'), findsOneWidget);
    // Renoncer laisse la saisie ouverte, sans rien enregistrer.
    await app.toucher(find.text('Annuler').last);
    expect(app.serveur.appels.last.$1, 'examen.verifier');
    await app.toucher(find.text('Enregistrer'));
    await app.toucher(find.text('Enregistrer malgré le conflit'));
    final (action, donnees) = app.serveur.appels.last;
    expect(action, 'examen.enregistrer');
    expect(donnees['id'], 'a');
    expect(donnees['minutes'], 120);
    expect(donnees['confirmer'], isTrue);
    expect(DateTime.parse('${donnees['debut']}').isUtc, isTrue);
  });

  testWidgets('sans conflit, l\'examen part directement', (tester) async {
    final db = await baseDemo();
    await db.doc('examens/a').set(_examen('Algorithmique', 5));
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    await app.ouvrir(AppRoutes.examens);
    await app.toucher(find.text('Algorithmique'));
    await app.toucher(find.text('Enregistrer'));
    expect(app.serveur.appels.last.$1, 'examen.enregistrer');
    expect(app.serveur.appels.last.$2['confirmer'], isNull);
  });

  testWidgets('enseignant : déclare une séance et une indisponibilité',
      (tester) async {
    final db = await baseDemo();
    final hier = DateTime.now().toUtc().subtract(const Duration(days: 1));
    final cle = hier.toIso8601String().substring(0, 10);
    await db.doc('edt/RSS_L2').set({
      'estActuelle': true,
      'filiere': 'RSS',
      'niveau': 'L2',
      'creneaux': [
        {
          'jour': hier.weekday - 1, 'heure': '08:00', 'fin': '10:00', //
          'matiereId': 'algo', 'matiere': 'Séance exceptionnelle', //
          'salle': 'A', 'type': 'Cours', 'id': 'x1', 'date': cle,
        },
      ],
    });
    final app = await AppTest.lancer(tester, uid: 'prof', db: db);
    await app.ouvrir(AppRoutes.mesHeures);
    if (hier.month != DateTime.now().toUtc().month) {
      await app.toucher(find.byTooltip('Mois précédent'));
    }
    expect(find.textContaining('obligation non renseignée'), findsOneWidget);
    await app.toucher(find.byTooltip('Déclarer'));
    await app.toucher(find.text('Séance assurée'));
    final (action, donnees) = app.serveur.appels.last;
    expect(action, 'heures.declarer');
    expect(donnees, containsPair('seanceId', 'x1'));
    expect(donnees, containsPair('date', cle));
    await app.toucher(find.text('Ajouter'));
    await app.toucher(find.text('Jour').last);
    await app.toucher(find.text('Mardi').last);
    await app.toucher(find.text('Enregistrer'));
    expect(app.serveur.appels.last.$1, 'indisponibilites.enregistrer');
    expect(app.serveur.appels.last.$2['plages'], [
      {'jour': 1, 'debut': '08:00', 'fin': '12:00'},
    ]);
  });

  testWidgets('scolarité : annuler demande confirmation', (tester) async {
    final db = await baseDemo();
    await db.doc('examens/a').set(_examen('Algorithmique', 5));
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    await app.ouvrir(AppRoutes.examens);
    await app.toucher(find.byTooltip('Annuler l\'examen'));
    expect(app.serveur.appels.where((a) => a.$1 == 'examen.annuler'), isEmpty);
    await app.toucher(find.text('Annuler l\'examen').last);
    expect(app.serveur.appels.last.$1, 'examen.annuler');
  });

  testWidgets('charge : heures par semaine et détail', (tester) async {
    final db = await baseDemo();
    await db.doc('matieres/libre').set({
      ...(await db.doc('matieres/algo').get()).data()!,
      'nom': 'Compilation',
      'enseignantId': '',
      'enseignantNom': '',
    });
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    await app.ouvrir(AppRoutes.charge);
    // Cinq séances d'une heure trente.
    expect(find.text('7 h 30'), findsOneWidget);
    expect(find.textContaining('Compilation (RSS L2)'), findsOneWidget);
    await app.toucher(find.text('Nadia Morel'));
    expect(find.textContaining('08:30 – 10:00'), findsWidgets);
  });

  testWidgets('ordinateur : un panneau utilise sa largeur', (tester) async {
    final app = await AppTest.lancer(tester,
        uid: 'admin', taille: const Size(1440, 900));
    await app.ouvrir(AppRoutes.charge);
    await app.toucher(find.text('Nadia Morel'));
    final matiere = find.ancestor(
        of: find.text('Algorithmique'), matching: find.byType(LigneDonnee));
    expect(tester.getSize(matiere).width, greaterThan(560));
  });

  testWidgets('le logo remplace l\'icône, dans le menu et le choix',
      (tester) async {
    final db = await baseDemo();
    await db.doc('identite/logo').set({'png': _png});
    final app = await AppTest.lancer(tester,
        uid: 'admin', db: db, taille: const Size(1440, 900));
    await app.ouvrir(AppRoutes.etablissements);
    expect(
        find.descendant(
            of: find.byType(LogoEtablissement), matching: find.byType(Image)),
        findsWidgets);
  });

  testWidgets('un logo est réduit, une image illisible est refusée',
      (tester) async {
    await tester.runAsync(() async {
      final petit = await preparerLogo(base64Decode(_png));
      expect(base64Decode(petit).sublist(1, 4), 'PNG'.codeUnits);
      await expectLater(preparerLogo(utf8.encode('<svg/>')), throwsA(anything));
    });
  });
}
