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

  testWidgets('scolarité : le conflit est signalé avant l\'envoi',
      (tester) async {
    final db = await baseDemo();
    await db.doc('examens/a').set(_examen('Algorithmique', 5));
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    await app.ouvrir(AppRoutes.examens);
    await app.toucher(find.text('Algorithmique'));
    expect(find.text('Enregistrer malgré le conflit'), findsNothing,
        reason: 'un examen n\'est pas en conflit avec lui-même');
    await app.toucher(find.text('Enregistrer'));
    final (action, donnees) = app.serveur.appels.last;
    expect(action, 'examen.enregistrer');
    expect(donnees['id'], 'a');
    expect(donnees['minutes'], 120);
    expect(DateTime.parse('${donnees['debut']}').isUtc, isTrue);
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
