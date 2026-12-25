import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';

import '../aide.dart';

/// Au-delà de 300 commentaires ou de 1 000 dossiers, les listes étaient
/// coupées avant d'être triées : les derniers messages et une partie des
/// étudiants disparaissaient sans avertissement.
void main() {
  Future<AppTest> classe(WidgetTester tester, int combien,
      {String uid = 'prof'}) async {
    final db = await baseDemo();
    await db.doc('classes/k1').set({
      'nom': 'Classe Réseaux',
      'matiereId': 'algo',
      'matiere': 'Algorithmique',
      'promoId': 'RSS_L2',
      'enseignants': ['prof'],
      'enseignantsNoms': ['Nadia Morel'],
      'groupes': <String>[],
      'archivee': false,
      'ouverte': true,
      'participants': 2,
    });
    await db.doc('members/etu').update({
      'classes': ['k1'],
      'cibles': ['RSS_L2', 'classe_k1'],
    });
    await db.doc('classes/k1/annonces/a1').set({
      'texte': 'Bienvenue',
      'auteurId': 'prof',
      'auteurNom': 'Nadia Morel',
      'publieLe': dansMinutes(-600),
      'commentaires': true,
      'epingle': false,
    });
    for (var i = 1; i <= combien; i++) {
      await db.doc('classes/k1/annonces/a1/commentaires/c$i').set({
        'texte': 'Message numéro $i.',
        'auteurId': 'etu',
        'auteurNom': 'Sara Benali',
        'le': dansMinutes(i - 400),
        'masque': i == 304,
      });
    }
    final app = await AppTest.lancer(tester, uid: uid, db: db);
    await app.ouvrir(uid == 'prof'
        ? '${AppRoutes.classesEnseignant}/k1'
        : '${AppRoutes.classesEtudiant}/k1');
    await tester.tap(find.text('Commentaires').first);
    await app.stabiliser();
    return app;
  }

  testWidgets('305 commentaires : le dernier est affiché, un nouveau aussi',
      (tester) async {
    final app = await classe(tester, 305);
    expect(find.textContaining('Message numéro 305.'), findsOneWidget);
    expect(find.textContaining('Message numéro 304.'), findsOneWidget,
        reason: 'l\'enseignant voit aussi le commentaire masqué');
    await app.db.doc('classes/k1/annonces/a1/commentaires/n1').set({
      'texte': 'Arrivé pendant la lecture',
      'auteurId': 'etu',
      'auteurNom': 'Sara Benali',
      'le': dansMinutes(0),
      'masque': false,
    });
    await app.stabiliser();
    expect(find.textContaining('Arrivé pendant la lecture'), findsOneWidget);
  });

  testWidgets('un étudiant ne voit pas le commentaire masqué', (tester) async {
    await classe(tester, 305, uid: 'etu');
    expect(find.textContaining('Message numéro 305.'), findsOneWidget);
    expect(find.textContaining('Message numéro 304.'), findsNothing);
  });

  testWidgets('1 005 inscriptions : le total est exact', (tester) async {
    final db = await baseDemo();
    for (var i = 1; i <= 1005; i++) {
      final n = '$i'.padLeft(4, '0');
      await db.doc('inscriptions/M$n').set({
        'matricule': 'M$n',
        'prenom': 'Étudiant',
        'nom': 'Nom$n',
        'email': 'm$n@unitrack.test',
        'promoId': 'RSS_L2',
        'filiere': 'RSS',
        'niveau': 'L2',
        'groupe': '',
        'campusId': '',
        'statut': 'active',
        'uid': '',
      });
    }
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    await app.ouvrir(AppRoutes.etudiantsScolarite);
    expect(find.text('1005 éléments'), findsOneWidget);
  });
}

Timestamp dansMinutes(int n) =>
    Timestamp.fromDate(DateTime.now().add(Duration(minutes: n)));
