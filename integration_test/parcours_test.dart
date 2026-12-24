// Parcours complet sur un appareil, contre les émulateurs Firebase locaux.
// Voir docs/TEST_REPORT.md pour le lancement.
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
import 'package:uni_track/core/providers/firebase_providers.dart';
import 'package:uni_track/core/providers/settings_provider.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/core/widgets/fichiers.dart';
import 'package:uni_track/core/widgets/ui.dart';
import 'package:uni_track/features/auth/providers/session_provider.dart';
import 'package:uni_track/features/recherche/lecteur_pdf_screen.dart';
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
        !surfaceConvertie) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConvertie = true;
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
      (await db.doc(chemin).get(const GetOptions(source: Source.server)))
          .data();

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

  testWidgets('deux universités et la console, de bout en bout', (t) async {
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

    // ─── Mot de passe oublié : le lien est bien créé, sans dire si le compte existe ───
    await toucher(t, find.textContaining('Mot de passe oublié'));
    await attendre(t, find.text('Envoyer le lien'));
    await t.enterText(
        find.byType(TextField).last, 'proprietaire@unitrack.test');
    await toucher(t, find.text('Envoyer le lien'));
    await attendre(t, find.text('Vérifiez vos emails'));
    final liens = await http.get(
        Uri.parse('http://${AppConfig.hoteEmulateurs}:9099/emulator/v1/'
            'projects/unitrack-2026/oobCodes'),
        headers: {'Authorization': 'Bearer owner'});
    expect(
        ((jsonDecode(liens.body) as Map)['oobCodes'] as List).any((c) =>
            c['requestType'] == 'PASSWORD_RESET' &&
            c['email'] == 'proprietaire@unitrack.test'),
        isTrue);
    await toucher(t, find.text('Retour à la connexion'));
    await attendre(t, find.text('Se connecter'));

    // ─── Mauvais mot de passe : message clair ───
    // Même compte que l'essai suivant : sur le web, le formulaire du navigateur
    // garde l'adresse saisie par le test et la remettrait.
    await connecter(t, 'proprietaire', '', motDePasse: 'mauvais-mot');
    await attendre(t, find.textContaining('incorrect'));

    // ─── Console du propriétaire : second facteur, puis virement validé ───
    await connecter(t, 'proprietaire', '');
    await attendre(t, find.text('Double authentification'), secondes: 40);
    await t.enterText(
        find.widgetWithText(TextField, 'Code').last, await codeRecu());
    await toucher(t, find.text('Confirmer'));
    for (var i = 0; i < 200 && chemin(t) != AppRoutes.console; i++) {
      await patienter(t, 1);
    }
    expect(chemin(t), AppRoutes.console);
    await patienter(t, 20);
    await capture(t, '40_console_vue_generale');
    await visiter(t, '41_console', {
      'etablissements': AppRoutes.consoleEtablissements,
      'offres': AppRoutes.consoleOffres,
      'facturation': AppRoutes.consoleFacturation,
      'assistance': AppRoutes.consoleAssistance,
      'parametres': AppRoutes.consoleParametres,
    });
    final virements = await db
        .collection('plateforme/v1/paiements')
        .where('statut', isEqualTo: 'declare')
        .get(const GetOptions(source: Source.server));
    final virement = virements.docs.single;
    await ouvrir(t, '/platform/facturation/${virement['factureId']}');
    await toucher(t, find.byTooltip('Plus d\'actions'));
    await toucher(t, find.text('Valider l\'encaissement'));
    await saisir(t, 'Montant lu sur le relevé', '120000');
    FocusManager.instance.primaryFocus?.unfocus();
    await capture(t, '42_console_encaissement');
    await toucher(
        t, find.widgetWithText(GradientButton, 'Valider l\'encaissement'));
    for (var i = 0;
        i < 30 && (await lire(virement.reference.path))!['statut'] != 'valide';
        i++) {
      await patienter(t, 5);
    }
    final facture =
        (await lire('plateforme/v1/factures/${virement['factureId']}'))!;
    expect((facture['statut'], facture['solde']), ('payee', 0));
    // Le règlement a ouvert l'espace, une seule fois.
    final contrat =
        (await lire('plateforme/v1/contrats/${facture['contratId']}'))!;
    expect((await lire('institutions/${contrat['institutionId']}'))!['acces'],
        'complet');
    await capture(t, '43_console_facture_reglee');
    await revenir(t, AppRoutes.console);
    // Aucun dossier d'étudiant, même pour le propriétaire.
    await expectLater(
        db
            .collection('institutions/${contrat['institutionId']}/inscriptions')
            .get(const GetOptions(source: Source.server)),
        throwsA(isA<FirebaseException>()));
    await deconnecter(t);

    // ─── Étudiant ───
    await connecter(t, 'etudiant', AppRoutes.dashboardEtudiant);
    final universiteA = etab(t);
    Future<Map<String, dynamic>?> serveur(String chemin) =>
        lire('$universiteA/$chemin');
    await attendre(t, find.textContaining('Prochain cours'));
    await capture(t, '02_etudiant_accueil');
    await visiter(t, '03_etudiant', {
      'aujourdhui': AppRoutes.aujourdhui,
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
      'classes': AppRoutes.classesEtudiant,
      'demarches': AppRoutes.demarches,
    });

    // La classe : cinq onglets, sans erreur.
    final classe =
        conteneur(t).read(currentUserProvider).requireValue!.classes.single;
    await ouvrir(t, '${AppRoutes.classesEtudiant}/$classe');
    for (final onglet in [
      'Fil', 'Travaux', 'Participants', 'Notes', 'Ressources' //
    ]) {
      await toucher(t, find.widgetWithText(Tab, onglet));
      await patienter(t, 10);
      expect(find.text('Chargement impossible'), findsNothing, reason: onglet);
      expect(t.takeException(), isNull, reason: onglet);
      await capture(t, '08_classe_${onglet.toLowerCase()}');
    }
    // La publication programmée n'est pas encore visible.
    await toucher(t, find.widgetWithText(Tab, 'Fil'));
    await attendre(t, find.textContaining('Bienvenue dans la classe'));
    expect(find.textContaining('Correction du TP 1'), findsNothing);
    await revenir(t, AppRoutes.dashboardEtudiant);

    // Recherche dans un vrai PDF : la page citée s'ouvre.
    await ouvrir(t, AppRoutes.recherche);
    await saisir(t, 'Notion, question ou titre', 'pivot au hasard');
    await attendre(t, find.textContaining('page 3'), secondes: 40);
    FocusManager.instance.primaryFocus?.unfocus();
    await capture(t, '03_etudiant_recherche');
    await toucher(t, find.textContaining('page 3'));
    await attendre(t, find.byType(LecteurPdfScreen));
    await patienter(t, 25);
    expect(t.takeException(), isNull);
    await capture(t, '03_etudiant_passage_original');
    await t.binding.handlePopRoute();
    await patienter(t);
    await saisir(t, 'Notion, question ou titre', 'introuvable');
    await attendre(t, find.textContaining('document scanné non indexé'));
    await revenir(t, AppRoutes.dashboardEtudiant);

    // Assistant sans modèle : réponse recopiée et citée.
    await ouvrir(t, AppRoutes.assistant);
    await saisir(
        t, 'Votre question sur un cours', 'Qu\'est-ce qu\'un tri stable ?');
    FocusManager.instance.primaryFocus?.unfocus();
    await attendre(t, find.byTooltip('Demander'));
    for (var i = 0;
        i < 40 && find.textContaining('page 2').evaluate().isEmpty;
        i++) {
      await toucher(t, find.byTooltip('Demander'));
    }
    expect(find.textContaining('ordre relatif'), findsWidgets);
    await capture(t, '03_etudiant_assistant');
    await revenir(t, AppRoutes.dashboardEtudiant);

    // Rendu d'un devoir, relu depuis le serveur.
    conteneur(t).read(routerProvider).push('/etudiant/devoirs/td2/rendu');
    await attendre(t, find.text('Soumettre le devoir'));
    await t.enterText(find.byType(TextField), 'Quatre sous-réseaux en /26.');
    FocusManager.instance.primaryFocus?.unfocus();
    await toucher(t, find.text('Soumettre le devoir'));
    await attendre(t, find.text('Modifier mon rendu'));
    await capture(t, '04_etudiant_devoir_rendu');
    final rendu = await db
        .doc('$universiteA/rendus/td2_etudiant')
        .get(const GetOptions(source: Source.server));
    expect(rendu['texte'], 'Quatre sous-réseaux en /26.');
    await t.binding.handlePopRoute();
    await patienter(t);

    // Pièce jointe : dépôt, puis relecture par le lien court du serveur.
    final piece = await conteneur(t).read(repositoryProvider).envoyerFichier(
          dossier: 'rendus',
          uid: 'etudiant',
          octets: utf8.encode('fichier fictif'),
          nom: 'note demo.txt',
        );
    expect(piece, startsWith('$universiteA/rendus/etudiant/'));
    final lien =
        await adresseFichier(conteneur(t).read(backendProvider), piece);
    expect((await http.get(lien)).body, 'fichier fictif');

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
        .collection('$universiteA/salles/promo_RSS_L2/messages')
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
    // Deux établissements : l'application demande lequel, puis n'ouvre que lui.
    await connecter(t, 'enseignant', AppRoutes.etablissements);
    await capture(t, '09_enseignant_etablissements');
    await entrer(t, 'Université Fictive B', 'Espace enseignant',
        AppRoutes.dashboardEnseignant);
    final universiteB = etab(t);
    expect(universiteB, isNot(universiteA));
    await ouvrir(t, AppRoutes.coursEnseignant);
    await attendre(t, find.textContaining('Graphes et parcours (B)'));
    expect(find.textContaining('Les tris'), findsNothing);
    await capture(t, '09_enseignant_cours_b');
    await entrer(t, 'Université Fictive A', 'Espace enseignant',
        AppRoutes.dashboardEnseignant);
    expect(etab(t), universiteA);
    await ouvrir(t, AppRoutes.coursEnseignant);
    await attendre(t, find.textContaining('Les tris'));
    expect(find.textContaining('(B)'), findsNothing);
    await revenir(t, AppRoutes.dashboardEnseignant);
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
      'classes': AppRoutes.classesEnseignant,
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
        .doc('$universiteA/rendus/td2_etudiant')
        .get(const GetOptions(source: Source.server));
    expect((corrige['statut'], corrige['note']), ('corrige', 18));
    await patienter(t, 10);
    await revenir(t, AppRoutes.dashboardEnseignant);

    // Un cours publié, puis un autre laissé en brouillon.
    for (final (titre, bouton) in [
      ('Files de priorité', 'Publier le cours'),
      ('Cours caché', 'Brouillon'),
    ]) {
      await ouvrir(t, AppRoutes.creerCours);
      await choisir(t, 'Matière', 'Algorithmique (RSS - L2)');
      await saisir(t, 'Titre du cours', titre);
      await saisir(t, 'Contenu du cours', 'Le tas binaire et ses usages.');
      FocusManager.instance.primaryFocus?.unfocus();
      await toucher(t, find.text(bouton));
      await patienter(t, 15);
      await revenir(t, AppRoutes.dashboardEnseignant);
    }

    // Notes : saisie, modification puis suppression, relues sur le serveur.
    final annee = conteneur(t).read(anneeEnCoursProvider);
    final lina = 'notes/algo_lina_$annee';
    for (final (valeur, attendu) in [('11,5', 11.5), ('13', 13), ('', null)]) {
      await ouvrir(t, '/enseignant/notes/algo');
      final champ = find.descendant(
          of: find.byWidgetPredicate((w) =>
              w is Semantics &&
              (w.properties.label ?? '').contains('Lina Djebbar')),
          matching: find.byType(TextField));
      await attendre(t, champ);
      await t.ensureVisible(champ.first);
      await t.enterText(champ.first, valeur);
      FocusManager.instance.primaryFocus?.unfocus();
      await patienter(t, 3);
      await toucher(t, find.text('Enregistrer 1 note'));
      await patienter(t, 15);
      expect((await serveur(lina))?['td'], attendu);
      await revenir(t, AppRoutes.dashboardEnseignant);
    }

    // Appel : absence enregistrée, puis annulée.
    Future<int> absences() async => (await db
            .collection('$universiteA/absences')
            .where('matiereId', isEqualTo: 'algo')
            .where('etudiantId', isEqualTo: 'youcef')
            .get(const GetOptions(source: Source.server)))
        .size;
    await ouvrir(t, '/enseignant/absences/algo');
    for (final attendu in [1, 0]) {
      await toucher(t, find.widgetWithText(SwitchListTile, 'Youcef Hamdi'));
      await toucher(t, find.textContaining('Enregistrer ·'));
      await patienter(t, 15);
      expect(await absences(), attendu);
    }
    await revenir(t, AppRoutes.dashboardEnseignant);
    await deconnecter(t);

    // ─── Demande d'accès en attente : aucune donnée ───
    await connecter(t, 'attente', AppRoutes.etablissements);
    await attendre(t, find.textContaining('attend la validation'));
    await capture(t, '13_demande_en_attente');
    await deconnecter(t);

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
      'examens': AppRoutes.examens,
      'charge': AppRoutes.charge,
      'profil': AppRoutes.profilScolarite,
      'etudiants': AppRoutes.etudiantsScolarite,
      'candidatures': AppRoutes.candidatures,
      'structure': AppRoutes.structure,
      'classes': AppRoutes.classesScolarite,
      'documents': AppRoutes.documents,
      'reclamations': AppRoutes.reclamations,
    });

    // Validation d'un compte en attente.
    await ouvrir(t, AppRoutes.utilisateurs);
    await toucher(t, find.widgetWithText(FilledButton, 'Valider'));
    await toucher(t, find.widgetWithText(FilledButton, 'Valider').last);
    for (var i = 0;
        i < 30 && (await serveur('members/attente'))!['statut'] != 'actif';
        i++) {
      await patienter(t, 5);
    }
    await capture(t, '22_scolarite_acces_valide');
    expect((await serveur('members/attente'))!['statut'], 'actif');
    await revenir(t, AppRoutes.dashboardScolarite);

    // Publication du semestre, puis rectification motivée.
    final resultat = 'resultats/${annee}_S1_etudiant';
    await ouvrir(t, AppRoutes.publierResultats);
    await choisir(t, 'Promotion', 'RSS - L2');
    await capture(t, '22_scolarite_apercu');
    await toucher(
        t, find.widgetWithText(GradientButton, 'Publier les résultats'));
    await toucher(t, find.widgetWithText(FilledButton, 'Publier'));
    await attendre(
        t, find.widgetWithText(GradientButton, 'Rectifier les résultats'),
        secondes: 30);
    final publie = (await serveur(resultat))!;
    expect((publie['publie'], publie['version']), (true, 1));
    await toucher(
        t, find.widgetWithText(GradientButton, 'Rectifier les résultats'));
    await saisir(t, 'Motif de la rectification', 'Vérification du parcours');
    await toucher(t, find.widgetWithText(FilledButton, 'Rectifier'));
    for (var i = 0; i < 30 && (await serveur(resultat))!['version'] != 2; i++) {
      await patienter(t, 5);
    }
    expect((await serveur(resultat))!['version'], 2);
    await capture(t, '23_scolarite_rectifie');
    await toucher(t, find.text('Historique des versions'));
    await attendre(t, find.byTooltip('Procès-verbal (PDF)'));
    expect(find.byTooltip('Procès-verbal (PDF)'), findsNWidgets(2));
    await capture(t, '23_scolarite_proces_verbal');
    await revenir(t, AppRoutes.dashboardScolarite);

    // L'examen de L3, encore brouillon, est annoncé.
    await ouvrir(t, AppRoutes.examens);
    await toucher(t, find.text('Virtualisation'));
    await toucher(t, find.text('Visible des étudiants'));
    await toucher(t, find.widgetWithText(GradientButton, 'Enregistrer'));
    await attendre(t, find.text('Examen enregistré'));
    await capture(t, '23_scolarite_examens');
    await revenir(t, AppRoutes.dashboardScolarite);
    await deconnecter(t);

    // ─── Direction : réglages, abonnement et export ───
    await connecter(t, 'directiona', AppRoutes.dashboardScolarite);
    await capture(t, '24_direction_accueil');
    await visiter(t, '25_direction', {
      'parametres': AppRoutes.parametres,
      'demarrage': AppRoutes.demarrage,
      'abonnement': AppRoutes.abonnement,
      'assistance': AppRoutes.assistance,
      'export': AppRoutes.export,
    });
    await deconnecter(t);

    // ─── Caisse : frais de A, sans les résultats ni l'abonnement ───
    await connecter(t, 'caisse', AppRoutes.dashboardScolarite);
    await visiter(t, '27_caisse', {'frais': AppRoutes.frais});
    for (final interdit in [AppRoutes.publierResultats, AppRoutes.abonnement]) {
      conteneur(t).read(routerProvider).go(interdit);
      await patienter(t, 12);
      expect(chemin(t), AppRoutes.dashboardScolarite, reason: interdit);
    }
    await deconnecter(t);

    // ─── Université B : mêmes codes, aucune donnée de A ───
    await connecter(t, 'mariem', AppRoutes.dashboardEtudiant);
    expect(etab(t), universiteB);
    await ouvrir(t, '/etudiant/matieres/algo');
    await attendre(t, find.textContaining('Graphes et parcours (B)'));
    expect(find.textContaining('Les tris'), findsNothing);
    expect(find.text('Files de priorité'), findsNothing);
    await capture(t, '26_etudiant_b');
    await revenir(t, AppRoutes.dashboardEtudiant);
    await ouvrir(t, '/chat/promo_RSS_L2');
    await attendre(t, find.textContaining('promo de B'));
    expect(find.text('Envoyé hors connexion'), findsNothing);
    await revenir(t, AppRoutes.dashboardEtudiant);
    await expectLater(
        lire('$universiteA/matieres/algo'), throwsA(isA<FirebaseException>()));
    await deconnecter(t);

    // ─── Autre promotion : rien de la L2 n'est visible ───
    await connecter(t, 'nour', AppRoutes.dashboardEtudiant);
    await ouvrir(t, AppRoutes.recherche);
    await saisir(t, 'Notion, question ou titre', 'hyperviseur');
    await attendre(t, find.textContaining('Hyperviseurs'));
    await saisir(t, 'Notion, question ou titre', 'tri rapide');
    await attendre(t, find.text('Aucun résultat'));
    FocusManager.instance.primaryFocus?.unfocus();
    await revenir(t, AppRoutes.dashboardEtudiant);
    // L'examen annoncé par la scolarité, et aucun de L2.
    await ouvrir(t, AppRoutes.edt);
    await attendre(t, find.text('Virtualisation'));
    expect(find.text('Algorithmique'), findsNothing);
    await capture(t, '28_etudiant_l3_examen');
    await revenir(t, AppRoutes.dashboardEtudiant);
    // Un accès direct à un espace interdit ramène à l'accueil.
    conteneur(t).read(routerProvider).go(AppRoutes.utilisateurs);
    await patienter(t, 12);
    expect(chemin(t), AppRoutes.dashboardEtudiant);
    await deconnecter(t);

    // ─── L'étudiant retrouve sa correction ───
    await connecter(t, 'etudiant', AppRoutes.dashboardEtudiant);
    conteneur(t).read(routerProvider).push('/etudiant/devoirs/td2/rendu');
    await attendre(t, find.text('Découpage exact.'));
    await capture(t, '30_etudiant_correction');
    await revenir(t, AppRoutes.dashboardEtudiant);

    // Le cours publié est là, le brouillon non.
    await ouvrir(t, '/etudiant/matieres/algo');
    await attendre(t, find.text('Files de priorité'));
    expect(find.text('Cours caché'), findsNothing);
    await revenir(t, AppRoutes.dashboardEtudiant);

    // Le bulletin affiche la moyenne publiée.
    await ouvrir(t, AppRoutes.bulletin);
    final moyenne = (publie['moyenneGenerale'] as num).toStringAsFixed(2);
    await attendre(t, find.textContaining(moyenne));
    await attendre(t, find.textContaining('Version 2'));
    await capture(t, '31_etudiant_bulletin_publie');
    await revenir(t, AppRoutes.dashboardEtudiant);
    await deconnecter(t);

    // ─── Inscription ───
    conteneur(t).read(routerProvider).push(AppRoutes.register);
    await patienter(t);
    await saisir(t, 'Prénom', 'Lou');
    await saisir(t, 'Nom', 'Nouveau');
    await saisir(t, 'Adresse email', 'lou@unitrack.test');
    await saisir(t, 'Mot de passe', 'demo1234');
    await saisir(t, 'Confirmer le mot de passe', 'demo1234');
    FocusManager.instance.primaryFocus?.unfocus();
    TextInput.finishAutofillContext(shouldSave: false);
    await toucher(t, find.text('Créer mon compte'));
    for (var i = 0; i < 100 && chemin(t) != AppRoutes.etablissements; i++) {
      await patienter(t, 1);
    }
    expect(chemin(t), AppRoutes.etablissements);
    // Un compte neuf n'appartient à aucun établissement.
    await attendre(t, find.text('Aucun établissement'));
    await deconnecter(t);
    binding.reportData = {...?binding.reportData, 'parcoursTermine': true};
  }, timeout: const Timeout(Duration(minutes: 25)));
}
