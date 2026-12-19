import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/settings_provider.dart';

import '../aide.dart';

const _etudiant = [
  AppRoutes.dashboardEtudiant,
  AppRoutes.matieres,
  '/etudiant/matieres/algo',
  '/etudiant/matieres/inconnue',
  AppRoutes.devoirs,
  '/etudiant/devoirs/tp1/rendu',
  AppRoutes.notes,
  AppRoutes.absences,
  AppRoutes.edt,
  AppRoutes.chatList,
  '/chat/promo_RSS_L2',
  '/chat/matiere_algo',
  AppRoutes.bulletin,
  AppRoutes.prediction,
  AppRoutes.simulateur,
  AppRoutes.profil,
  AppRoutes.notifications,
  AppRoutes.settings,
];
const _enseignant = [
  AppRoutes.dashboardEnseignant,
  AppRoutes.coursEnseignant,
  AppRoutes.creerCours,
  AppRoutes.creerDevoir,
  AppRoutes.rendus,
  '/enseignant/rendus/tp1_karim',
  '/enseignant/rendus/inconnu',
  AppRoutes.notesEnseignant,
  '/enseignant/notes/maths',
  AppRoutes.absencesEnseignant,
  AppRoutes.edtEnseignant,
  AppRoutes.profilEnseignant,
];
const _scolarite = [
  AppRoutes.dashboardScolarite,
  AppRoutes.configCalcul,
  AppRoutes.credits,
  AppRoutes.publierResultats,
  AppRoutes.publierEdt,
  AppRoutes.utilisateurs,
  AppRoutes.statistiques,
  AppRoutes.profilScolarite,
];
const _deconnecte = [
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword
];

/// Chaque écran s'affiche sans débordement ni exception, puis se referme.
void main() {
  const formats = [
    ('petit téléphone', Size(320, 568), 1.0, false),
    ('texte agrandi', Size(390, 844), 1.5, false),
    ('paysage sombre', Size(844, 390), 1.0, true),
    ('tablette', Size(1024, 1366), 1.0, false),
  ];
  for (final (nom, taille, echelle, sombre) in formats) {
    for (final (uid, routes) in [
      (null, _deconnecte),
      ('etu', _etudiant),
      ('prof', _enseignant),
      ('admin', _scolarite),
    ]) {
      testWidgets('$nom · ${uid ?? 'hors session'}', (tester) async {
        final app = await AppTest.lancer(tester,
            uid: uid, taille: taille, echelleTexte: echelle);
        if (sombre) await app.container.read(themeProvider.notifier).toggle();
        final accueil = app.chemin;
        for (final route in routes) {
          if (route != accueil) await app.ouvrir(route);
          expect(app.chemin, route);
          expect(tester.takeException(), isNull, reason: '$route ($nom)');
          expect(find.byType(CircularProgressIndicator), findsNothing,
              reason: 'chargement infini sur $route');
          if (route == accueil) continue;
          // Le bouton retour du système ramène à l'accueil, sans écran noir.
          await tester.binding.handlePopRoute();
          await app.stabiliser();
          expect(app.chemin, accueil, reason: 'retour depuis $route');
        }
      });
    }
  }

  testWidgets('une base vide affiche des états vides, pas d\'erreur',
      (tester) async {
    final db = await baseDemo();
    for (final c in [
      'matieres', 'devoirs', 'notes', 'absences', 'edt', 'salles', //
      'resultats', 'modules', 'cours', 'rendus'
    ]) {
      for (final d in (await db.collection(c).get()).docs) {
        await d.reference.delete();
      }
    }
    for (final (uid, routes) in [
      ('etu', _etudiant),
      ('prof', _enseignant),
      ('admin', _scolarite),
    ]) {
      final app = await AppTest.lancer(tester, uid: uid, db: db);
      for (final route in routes.skip(1)) {
        await app.ouvrir(route);
        expect(tester.takeException(), isNull, reason: route);
        expect(find.byType(CircularProgressIndicator), findsNothing,
            reason: route);
        expect(find.text('Chargement impossible'), findsNothing, reason: route);
        await tester.binding.handlePopRoute();
        await app.stabiliser();
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('cibles tactiles et libellés accessibles', (tester) async {
    final semantique = tester.ensureSemantics();
    for (final (uid, routes) in [
      (null, _deconnecte),
      ('etu', _etudiant),
      ('prof', _enseignant),
      ('admin', _scolarite),
    ]) {
      final app = await AppTest.lancer(tester, uid: uid);
      for (final route in routes) {
        if (route != app.chemin) await app.ouvrir(route);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline),
            reason: route);
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline),
            reason: route);
      }
      await tester.pumpWidget(const SizedBox());
    }
    semantique.dispose();
  });

  testWidgets('la barre d\'état reste lisible', (tester) async {
    final app = await AppTest.lancer(tester, uid: 'etu');
    Brightness? icones() => SystemChrome.latestStyle?.statusBarIconBrightness;
    for (final route in [AppRoutes.dashboardEtudiant, AppRoutes.edt]) {
      if (route != app.chemin) await app.ouvrir(route);
      expect(icones(), Brightness.dark, reason: route);
    }
    await app.ouvrir('/etudiant/matieres/algo');
    expect(icones(), Brightness.light, reason: 'bandeau violet');
    await app.container.read(themeProvider.notifier).toggle();
    await tester.binding.handlePopRoute();
    await app.stabiliser();
    expect(icones(), Brightness.light, reason: 'mode sombre');
  });
}
