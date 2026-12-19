// Parcours complet sur un appareil, contre les émulateurs Firebase locaux.
// Voir docs/TEST_REPORT.md pour le lancement.
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:uni_track/core/config/app_config.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/providers/settings_provider.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/main.dart' as app;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Paresseux : Firebase n'est initialisé que par app.main().
  late final db = FirebaseFirestore.instance;
  var surfaceConvertie = false;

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
    if (Platform.isAndroid && !surfaceConvertie) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConvertie = true;
    }
    await patienter(t, 4);
    await binding.takeScreenshot(nom);
  }

  Future<void> toucher(WidgetTester t, Finder f) async {
    await attendre(t, f);
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await patienter(t);
  }

  Future<void> connecter(WidgetTester t, String compte, String accueil,
      {String motDePasse = 'demo1234'}) async {
    await attendre(t, find.text('Se connecter'));
    await t.enterText(find.widgetWithText(TextField, 'Adresse email'),
        '$compte@unitrack.test');
    await t.enterText(
        find.widgetWithText(TextField, 'Mot de passe'), motDePasse);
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
    await toucher(t, find.byTooltip('Se déconnecter'));
    await toucher(t, find.widgetWithText(FilledButton, 'Se déconnecter'));
    await attendre(t, find.text('Se connecter'));
  }

  /// Ouvre chaque écran, vérifie l'absence d'erreur, capture et revient.
  Future<void> visiter(
      WidgetTester t, String prefixe, Map<String, String> ecrans) async {
    final accueil = chemin(t);
    for (final MapEntry(key: nom, value: route) in ecrans.entries) {
      conteneur(t).read(routerProvider).push(route);
      await patienter(t, 12);
      for (var i = 0;
          i < 100 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(chemin(t), route);
      expect(find.byType(CircularProgressIndicator), findsNothing,
          reason: route);
      expect(find.text('Chargement impossible'), findsNothing, reason: route);
      expect(t.takeException(), isNull, reason: route);
      await capture(t, '${prefixe}_$nom');
      await t.binding.handlePopRoute();
      await patienter(t);
      expect(chemin(t), accueil, reason: 'retour depuis $route');
    }
  }

  testWidgets('les trois rôles, de bout en bout', (t) async {
    expect(AppConfig.emulateurs, isTrue,
        reason: 'Lancer avec --dart-define=USE_FIREBASE_EMULATORS=true');
    await app.main();
    await patienter(t, 20);
    // Une session laissée par un lancement précédent est conservée : on la ferme.
    if (FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
    await attendre(t, find.text('Se connecter'));
    await capture(t, '01_connexion');

    // ─── Mauvais mot de passe : message clair ───
    await connecter(t, 'etudiant', '', motDePasse: 'mauvais-mot');
    await attendre(t, find.textContaining('incorrect'));

    // ─── Étudiant ───
    await connecter(t, 'etudiant', AppRoutes.dashboardEtudiant);
    await attendre(t, find.text('12.3/20'));
    await capture(t, '02_etudiant_accueil');
    await visiter(t, '03_etudiant', {
      'matieres': AppRoutes.matieres,
      'matiere': '/etudiant/matieres/algo',
      'devoirs': AppRoutes.devoirs,
      'notes': AppRoutes.notes,
      'absences': AppRoutes.absences,
      'edt': AppRoutes.edt,
      'discussions': AppRoutes.chatList,
      'salon': '/chat/promo_RSS_L2',
      'bulletin': AppRoutes.bulletin,
      'prediction': AppRoutes.prediction,
      'simulateur': AppRoutes.simulateur,
      'notifications': AppRoutes.notifications,
      'profil': AppRoutes.profil,
      'reglages': AppRoutes.settings,
    });

    // Rendu d'un devoir, relu depuis le serveur.
    conteneur(t).read(routerProvider).push('/etudiant/devoirs/td2/rendu');
    await attendre(t, find.text('Soumettre le devoir'));
    await t.enterText(find.byType(TextField), 'Quatre sous-réseaux en /26.');
    FocusManager.instance.primaryFocus?.unfocus();
    await toucher(t, find.text('Soumettre le devoir'));
    await attendre(t, find.text('Modifier mon rendu'));
    await capture(t, '04_etudiant_devoir_rendu');
    final rendu = await db
        .doc('rendus/td2_etudiant')
        .get(const GetOptions(source: Source.server));
    expect(rendu['texte'], 'Quatre sous-réseaux en /26.');
    await t.binding.handlePopRoute();
    await patienter(t);

    // Pièce jointe : envoi et relecture dans Storage.
    final fichier = File('${Directory.systemTemp.path}/note demo.txt');
    await fichier.writeAsString('fichier fictif');
    final adresse = await conteneur(t).read(repositoryProvider).envoyerFichier(
          dossier: 'rendus',
          uid: 'etudiant',
          fichier: fichier,
          nom: 'note demo.txt',
        );
    final reponse =
        await (await HttpClient().getUrl(Uri.parse(adresse))).close();
    expect(await reponse.transform(utf8.decoder).join(), 'fichier fictif');

    // Hors connexion : le message s'affiche, puis part au retour du réseau.
    conteneur(t).read(routerProvider).push('/chat/promo_RSS_L2');
    await attendre(t, find.byTooltip('Envoyer'));
    await db.disableNetwork();
    await t.enterText(find.byType(TextField), 'Envoyé hors connexion');
    await toucher(t, find.byTooltip('Envoyer'));
    await attendre(t, find.text('Envoyé hors connexion'));
    FocusManager.instance.primaryFocus?.unfocus();
    await capture(t, '05_etudiant_hors_connexion');
    await db.enableNetwork();
    await db.waitForPendingWrites();
    final recu = await db
        .collection('salles/promo_RSS_L2/messages')
        .where('salleId', isEqualTo: 'promo_RSS_L2')
        .get(const GetOptions(source: Source.server));
    expect(recu.docs.map((d) => d['texte']), contains('Envoyé hors connexion'));
    await t.binding.handlePopRoute();
    await patienter(t);

    // Mode sombre et arabe (droite à gauche).
    await conteneur(t).read(themeProvider.notifier).toggle();
    await capture(t, '06_etudiant_sombre');
    await conteneur(t).read(themeProvider.notifier).toggle();
    await conteneur(t).read(localeProvider.notifier).setLocale('ar');
    await capture(t, '07_etudiant_arabe');
    await conteneur(t).read(localeProvider.notifier).setLocale('fr');

    // Mise en arrière-plan puis retour.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await patienter(t);
    expect(chemin(t), AppRoutes.dashboardEtudiant);
    await deconnecter(t);

    // ─── Enseignant ───
    await connecter(t, 'enseignant', AppRoutes.dashboardEnseignant);
    await capture(t, '10_enseignant_accueil');
    await visiter(t, '11_enseignant', {
      'cours': AppRoutes.coursEnseignant,
      'creer_cours': AppRoutes.creerCours,
      'creer_devoir': AppRoutes.creerDevoir,
      'rendus': AppRoutes.rendus,
      'notes': '/enseignant/notes/algo',
      'absences': '/enseignant/absences/algo',
      'edt': AppRoutes.edtEnseignant,
      'profil': AppRoutes.profilEnseignant,
    });
    conteneur(t).read(routerProvider).push('/enseignant/rendus/td2_etudiant');
    await attendre(t, find.text('Valider la correction'));
    await t.enterText(find.widgetWithText(TextField, 'Note sur 20'), '18');
    await t.enterText(
        find.widgetWithText(TextField, "Commentaire pour l'étudiant"),
        'Découpage exact.');
    FocusManager.instance.primaryFocus?.unfocus();
    await patienter(t, 3);
    await capture(t, '12_enseignant_correction');
    await toucher(t, find.text('Valider la correction'));
    final corrige = await db
        .doc('rendus/td2_etudiant')
        .get(const GetOptions(source: Source.server));
    expect((corrige['statut'], corrige['note']), ('corrige', 18));
    await patienter(t, 10);
    if (chemin(t) != AppRoutes.dashboardEnseignant) {
      await t.binding.handlePopRoute();
      await patienter(t);
    }
    await deconnecter(t);

    // ─── Compte non validé ───
    await connecter(t, 'attente', AppRoutes.compteEnAttente);
    await capture(t, '13_compte_en_attente');
    await toucher(t, find.text('Se déconnecter'));
    if (find
            .widgetWithText(FilledButton, 'Se déconnecter')
            .evaluate()
            .isNotEmpty &&
        find.text('Annuler').evaluate().isNotEmpty) {
      await toucher(
          t, find.widgetWithText(FilledButton, 'Se déconnecter').last);
    }
    await attendre(t, find.text('Se connecter'));

    // ─── Scolarité ───
    await connecter(t, 'scolarite', AppRoutes.dashboardScolarite);
    await capture(t, '20_scolarite_accueil');
    await visiter(t, '21_scolarite', {
      'utilisateurs': AppRoutes.utilisateurs,
      'statistiques': AppRoutes.statistiques,
      'credits': AppRoutes.credits,
      'config': AppRoutes.configCalcul,
      'resultats': AppRoutes.publierResultats,
      'edt': AppRoutes.publierEdt,
      'profil': AppRoutes.profilScolarite,
    });
    await deconnecter(t);

    // ─── L'étudiant retrouve sa correction ───
    await connecter(t, 'etudiant', AppRoutes.dashboardEtudiant);
    conteneur(t).read(routerProvider).push('/etudiant/devoirs/td2/rendu');
    await attendre(t, find.text('Découpage exact.'));
    await capture(t, '30_etudiant_correction');
    binding.reportData = {...?binding.reportData, 'parcoursTermine': true};
  }, timeout: const Timeout(Duration(minutes: 8)));
}
