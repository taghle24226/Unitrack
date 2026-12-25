// Gestes communs aux parcours sur appareil, contre les émulateurs locaux.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:uni_track/core/config/app_config.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/core/widgets/ui.dart';
import 'package:uni_track/main.dart' as app;

final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

/// À appeler en premier : le moteur de test doit exister avant les parcours.
void initialiser() => binding.toString();

// Paresseux : Firebase n'est initialisé que par app.main().
final db = FirebaseFirestore.instance;
var _surfaceConvertie = false;

Future<void> patienter(WidgetTester t, [int dixiemes = 8]) async {
  for (var i = 0; i < dixiemes; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> attendre(WidgetTester t, Finder f, {int secondes = 15}) async {
  for (var i = 0; i < secondes * 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
    if (f.evaluate().isNotEmpty) return;
  }
  // L'écran au moment de l'échec dit souvent pourquoi.
  await binding.takeScreenshot('echec');
  fail('Introuvable après $secondes s : $f');
}

ProviderContainer conteneur(WidgetTester t) =>
    ProviderScope.containerOf(t.element(find.byType(MaterialApp)));

String chemin(WidgetTester t) => conteneur(t)
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .last
    .matchedLocation;

Future<void> capture(WidgetTester t, String nom) async {
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !_surfaceConvertie) {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConvertie = true;
  }
  await patienter(t, 4);
  await binding.takeScreenshot(nom);
}

Future<void> toucher(WidgetTester t, Finder f) async {
  await attendre(t, f);
  // Au milieu : en haut, la barre translucide recouvrirait la cible.
  await Scrollable.ensureVisible(t.element(f.first), alignment: 0.5);
  // Le clavier qui se ferme déplace la cible : attendre qu'elle s'arrête.
  for (var i = 0; i < 20; i++) {
    final avant = t.getCenter(f.first);
    await patienter(t, 2);
    if (t.getCenter(f.first) == avant) break;
  }
  await t.tap(f.first);
  await patienter(t);
}

Future<void> connecter(WidgetTester t, String compte, String accueil,
    {String motDePasse = 'demo1234'}) async {
  await attendre(t, find.text('Se connecter'));
  await t.enterText(
      find.widgetWithText(TextField, 'Adresse email'), '$compte@unitrack.test');
  await t.enterText(find.widgetWithText(TextField, 'Mot de passe'), motDePasse);
  FocusManager.instance.primaryFocus?.unfocus();
  // Évite que la fenêtre iOS « Enregistrer le mot de passe » masque les captures.
  TextInput.finishAutofillContext(shouldSave: false);
  await patienter(t, 3);
  await toucher(t, find.text('Se connecter'));
  if (accueil.isEmpty) return;
  for (var i = 0; i < 150 && chemin(t) != accueil; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(chemin(t), accueil);
  await patienter(t, 10);
}

Future<void> deconnecter(WidgetTester t) async {
  // Icône sur téléphone et tablette, ligne du panneau latéral sur ordinateur.
  final icone = find.byTooltip('Se déconnecter');
  await toucher(
      t, icone.evaluate().isEmpty ? find.text('Se déconnecter') : icone);
  await toucher(t, find.widgetWithText(FilledButton, 'Se déconnecter'));
  await attendre(t, find.text('Se connecter'));
}

Future<void> ouvrir(WidgetTester t, String route) async {
  conteneur(t).read(routerProvider).push(route);
  await patienter(t, 12);
}

/// Revient à l'accueil, quel que soit le nombre d'écrans empilés.
Future<void> revenir(WidgetTester t, String accueil) async {
  for (var i = 0; i < 5 && chemin(t) != accueil; i++) {
    await t.binding.handlePopRoute();
    await patienter(t);
  }
  expect(chemin(t), accueil);
}

Future<void> saisir(WidgetTester t, String label, String texte) async {
  final champ = find.widgetWithText(TextField, label);
  await attendre(t, champ);
  await t.ensureVisible(champ.first);
  await t.enterText(champ.first, texte);
  await patienter(t, 2);
}

Future<void> choisir(WidgetTester t, String label, String choix) async {
  await toucher(
      t,
      find.ancestor(
          of: find.text(label), matching: find.byType(InputDecorator)));
  await toucher(t, find.text(choix).hitTestable().last);
}

/// Dossier de l'établissement ouvert dans l'application.
String etab(WidgetTester t) =>
    'institutions/${conteneur(t).read(institutionIdProvider)}';

/// Document relu sur le serveur, jamais dans le cache.
Future<Map<String, dynamic>?> lire(String chemin) async =>
    (await db.doc(chemin).get(const GetOptions(source: Source.server))).data();

/// Dernier code « envoyé » par l'émulateur Auth.
Future<String> codeRecu() async {
  final r = await http.get(
      Uri.parse('http://${AppConfig.hoteEmulateurs}:9099/emulator/v1/'
          'projects/unitrack-2026/verificationCodes'),
      headers: {'Authorization': 'Bearer owner'});
  final codes = (jsonDecode(r.body) as Map)['verificationCodes'] as List;
  return (codes.last as Map)['code'] as String;
}

/// Choisit un établissement dans « Mes établissements ».
Future<void> entrer(
    WidgetTester t, String nom, String espace, String accueil) async {
  if (chemin(t) != AppRoutes.etablissements) {
    conteneur(t).read(routerProvider).go(AppRoutes.etablissements);
    await patienter(t);
  }
  await toucher(
      t,
      find.descendant(
          of: find.ancestor(of: find.text(nom), matching: find.byType(Carte)),
          matching: find.text(espace)));
  for (var i = 0; i < 100 && chemin(t) != accueil; i++) {
    await patienter(t, 1);
  }
  expect(chemin(t), accueil);
  await patienter(t, 10);
}

/// Ouvre chaque écran, vérifie l'absence d'erreur, capture et revient.
Future<void> visiter(
    WidgetTester t, String prefixe, Map<String, String> ecrans) async {
  final accueil = chemin(t);
  for (final MapEntry(key: nom, value: route) in ecrans.entries) {
    conteneur(t).read(routerProvider).push(route);
    await patienter(t, 12);
    for (var i = 0;
        i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
        i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(chemin(t), route);
    expect(find.byType(CircularProgressIndicator), findsNothing, reason: route);
    expect(find.text('Chargement impossible'), findsNothing, reason: route);
    expect(t.takeException(), isNull, reason: route);
    await capture(t, '${prefixe}_$nom');
    await t.binding.handlePopRoute();
    await patienter(t);
    expect(chemin(t), accueil, reason: 'retour depuis $route');
  }
}

/// Lance l'application, session fermée.
Future<void> demarrer(WidgetTester t) async {
  expect(AppConfig.emulateurs, isTrue,
      reason: 'Lancer avec --dart-define=USE_FIREBASE_EMULATORS=true');
  await app.main();
  await patienter(t, 20);
  // Une session laissée par un lancement précédent est conservée : on la ferme.
  if (FirebaseAuth.instance.currentUser != null) {
    await FirebaseAuth.instance.signOut();
  }
  await attendre(t, find.text('Se connecter'));
}
