import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/widgets/ui.dart';
import 'package:uni_track/features/scolarite/resultats/publier_resultats_screen.dart';

import '../aide.dart';

/// Défauts constatés sur 31dc0d1. Chaque test échouait avant correction.
void main() {
  testWidgets('seuil 12, moyenne 11 : pas de coche de réussite',
      (tester) async {
    final db = await baseDemo();
    await db.doc('config_calcul/defaut').set({'seuilSemestre': 12});
    await db.doc('notes/algo_etu').update({'td': 11, 'tp': 11});
    final app = await AppTest.lancer(tester, uid: 'etu', db: db);
    await app.ouvrir(AppRoutes.notes);
    expect(find.text('11.00 / 20'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('seuil 8,5 : jamais affiché 9', (tester) async {
    final db = await baseDemo();
    await db.doc('config_calcul/defaut').set({'seuilMatiere': 8.5});
    await db.doc('notes/algo_etu').delete();
    await db.doc('notes/maths_etu').set({
      'etudiantId': 'etu',
      'matiereId': 'maths',
      'td': 0,
      'updatedAt': dans(-4),
    });
    await db.doc('config_calcul/defaut').set(
        {'seuilMatiere': 8.5, 'poidsTDsansTP': 0.6, 'poidsExamSansTP': 0.4});
    final app = await AppTest.lancer(tester, uid: 'etu', db: db);
    await app.ouvrir(AppRoutes.prediction);
    expect(find.textContaining('Seuil de 9'), findsNothing);
    expect(find.textContaining('8.5'), findsWidgets);
  });

  testWidgets('note minimale 10,04 : 10,0 n\'est pas conseillé',
      (tester) async {
    final db = await baseDemo();
    await db.doc('notes/algo_etu').delete();
    await db.doc('notes/maths_etu').set({
      'etudiantId': 'etu',
      'matiereId': 'maths',
      'td': 4.94,
      'updatedAt': dans(-4),
    });
    final app = await AppTest.lancer(tester, uid: 'etu', db: db);
    await app.ouvrir(AppRoutes.prediction);
    expect(find.textContaining('10.0/20'), findsNothing);
    expect(find.textContaining('10.1/20'), findsOneWidget);
  });

  testWidgets('S1 à 8 et S2 à 16 ne se mélangent pas', (tester) async {
    final db = await baseDemo();
    await db.doc('matieres/algo').update({'coefficient': 1});
    await db.doc('matieres/maths').update({'semestre': 'S2'});
    await db.doc('notes/algo_etu').update({'td': 8, 'tp': 8});
    await db.doc('notes/maths_etu').set({
      'etudiantId': 'etu',
      'matiereId': 'maths',
      'td': 16,
      'updatedAt': dans(-4),
    });
    final app = await AppTest.lancer(tester, uid: 'etu', db: db);
    await app.ouvrir(AppRoutes.notes);
    expect(find.text('12.00 / 20'), findsNothing);
  });

  testWidgets('une seconde publication ne remplace pas la première en silence',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'admin');
    await app.ouvrir(AppRoutes.publierResultats);
    await app.toucher(find.text('DSI - L1'));
    await app.toucher(find.text('RSS - L2').last);
    Future<void> publier() async {
      await app.toucher(find.byType(GradientButton));
      if (find.widgetWithText(FilledButton, 'Publier').evaluate().isNotEmpty) {
        await app.toucher(find.widgetWithText(FilledButton, 'Publier'));
      }
    }

    Future<double> moyenne() async => (await app.db
            .collection('resultats')
            .where('etudiantId', isEqualTo: 'etu')
            .where('semestre', isEqualTo: 'S1')
            .get())
        .docs
        .single['moyenneGenerale'];
    await publier();
    final premiere = await moyenne();
    await app.db.doc('notes/algo_etu').update({'td': 0, 'tp': 0});
    app.container.invalidate(apercuResultatsProvider);
    await app.stabiliser();
    await publier();
    // Une rectification sans motif ne part pas.
    final envoyer = find.widgetWithText(FilledButton, 'Rectifier');
    expect(tester.widget<FilledButton>(envoyer).onPressed, isNull);
    expect(await moyenne(), premiere);
    await tester.enterText(find.byType(TextField), 'Notes de TD erronées');
    await tester.pump();
    await app.toucher(envoyer);
    expect(await moyenne(), lessThan(premiere));
    final versions = await app.db
        .collection('publications')
        .get()
        .then((s) => s.docs.single.reference.collection('versions').get());
    expect(versions.docs, hasLength(2));
    expect(versions.docs.last['motif'], 'Notes de TD erronées');
  });

  testWidgets('le dépôt distingue l\'heure de l\'appareil de celle du serveur',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'etu');
    await app.ouvrir('/etudiant/devoirs/tp1/rendu');
    await tester.enterText(find.byType(TextField), 'Ma solution');
    await app.toucher(find.text('Soumettre le devoir'));
    final rendu = (await app.lire('rendus/tp1_etu'))!;
    expect(rendu['horodatage'], 'serveur');
    expect(rendu['deposeLocalAt'], isNotNull);
  });

  testWidgets('« Prédiction IA » n\'est plus annoncée', (tester) async {
    final app = await AppTest.lancer(tester, uid: 'etu');
    await app.ouvrir(AppRoutes.prediction);
    expect(find.textContaining('Prédiction IA'), findsNothing);
  });
}
