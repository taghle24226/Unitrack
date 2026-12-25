import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/providers/notification_provider.dart';
import 'package:uni_track/core/providers/settings_provider.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/core/widgets/ui.dart';

import '../aide.dart';

void main() {
  group('Connexion', () {
    testWidgets('champs invalides signalés, puis connexion', (tester) async {
      final app =
          await AppTest.lancer(tester, auth: session('etu', connecte: false));
      expect(app.chemin, AppRoutes.login);
      await app.toucher(find.text('Se connecter'));
      expect(find.text('Email requis'), findsOneWidget);
      await app.saisir('Adresse email', 'etu@unitrack.test');
      await app.saisir('Mot de passe', 'demo1234');
      await app.toucher(find.text('Se connecter'));
      expect(app.chemin, AppRoutes.dashboardEtudiant);
      expect(find.textContaining('Sara'), findsWidgets);
    });

    testWidgets('une inscription ne donne aucun rôle', (tester) async {
      final app = await AppTest.lancer(tester, auth: MockFirebaseAuth());
      await app.ouvrir(AppRoutes.register);
      expect(find.text('Scolarité'), findsNothing);
      await _inscrire(app);
      expect(app.chemin, AppRoutes.etablissements);
      expect(find.text('Aucun établissement'), findsOneWidget);
      final nouveau = (await app.db.racine
              .collection('users')
              .where('nom', isEqualTo: 'Nouveau')
              .get())
          .docs
          .single;
      expect(nouveau.data().keys,
          unorderedEquals(['prenom', 'nom', 'email', 'createdAt']));
    });

    testWidgets('demander l\'accès avec le code de l\'établissement',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'libre');
      await app.toucher(find.text('Rejoindre un établissement'));
      await tester.enterText(find.byType(TextField), 'DUNES234');
      await app.toucher(find.text('Continuer'));
      expect(find.text('Université des Dunes'), findsOneWidget);
      await app.toucher(find.text('Envoyer ma demande'));
      final (action, donnees) = app.serveur.appels.last;
      expect(action, 'adhesion.demander');
      expect(donnees, {
        'code': 'DUNES234',
        'role': 'etudiant',
        'filiere': 'RSS',
        'niveau': 'L1'
      });
      expect(app.chemin, AppRoutes.etablissements);
    });

    testWidgets('accès en attente, puis ouvert sans reconnexion',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'attente');
      expect(app.chemin, AppRoutes.etablissements);
      expect(find.text('En attente'), findsOneWidget);
      await app.modifierMembre('attente', {'statut': 'actif'});
      await app.toucher(find.text('Espace enseignant'));
      expect(app.chemin, AppRoutes.dashboardEnseignant);
      // Et refermé dès la suspension.
      await app.modifierMembre('attente', {'statut': 'suspendu'});
      expect(app.chemin, AppRoutes.etablissements);
      expect(find.text('Suspendu'), findsOneWidget);
    });

    testWidgets('étudiant sans promotion : page d\'attente', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'neuf');
      expect(app.chemin, AppRoutes.sansPromotion);
      await app.modifierMembre('neuf', {
        'filiere': 'RSS',
        'niveau': 'L1',
        'promoId': 'RSS_L1',
        'cibles': ['RSS_L1'],
      });
      await app.stabiliser();
      expect(app.chemin, AppRoutes.dashboardEtudiant);
    });

    testWidgets('déconnexion confirmée, puis autre compte', (tester) async {
      final auth = session('etu');
      final app = await AppTest.lancer(tester, auth: auth);
      await app.toucher(find.byTooltip('Se déconnecter'));
      await app.toucher(find.text('Annuler'));
      expect(app.chemin, AppRoutes.dashboardEtudiant);
      await app.toucher(find.byTooltip('Se déconnecter'));
      await app.toucher(find.widgetWithText(FilledButton, 'Se déconnecter'));
      expect(app.chemin, AppRoutes.login);

      auth.mockUser = MockUser(uid: 'prof', email: 'prof@unitrack.test');
      await app.saisir('Adresse email', 'prof@unitrack.test');
      await app.saisir('Mot de passe', 'demo1234');
      await app.toucher(find.text('Se connecter'));
      expect(app.chemin, AppRoutes.dashboardEnseignant);
      expect(find.textContaining('Sara'), findsNothing);
    });

    testWidgets('un étudiant ne peut pas ouvrir un écran de scolarité',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      app.container.read(routerProvider).go(AppRoutes.publierResultats);
      await app.stabiliser();
      expect(app.chemin, AppRoutes.dashboardEtudiant);
    });
  });

  group('Étudiant', () {
    testWidgets('rendre un devoir, puis voir sa correction', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      await app.ouvrir(AppRoutes.devoirs);
      await app.toucher(find.text('TP Tri rapide'));
      await app.toucher(find.text('Soumettre le devoir'));
      expect(await app.lire('rendus/tp1_etu'), isNull);
      await tester.enterText(find.byType(TextField), 'Ma solution');
      await app.toucher(find.text('Soumettre le devoir'));
      final rendu = (await app.lire('rendus/tp1_etu'))!;
      expect(rendu['texte'], 'Ma solution');
      expect(rendu['enseignantId'], 'prof');
      expect(find.text('Modifier mon rendu'), findsOneWidget);

      await app.db
          .doc('rendus/tp1_etu')
          .update({'statut': 'corrige', 'note': 17, 'feedback': 'Bravo'});
      await app.stabiliser();
      expect(find.text('Bravo'), findsOneWidget);
      expect(find.text('17.0/20'), findsOneWidget);
      expect(find.text('Modifier mon rendu'), findsNothing);
    });

    testWidgets('moyenne calculée à partir des vraies notes', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      await app.ouvrir(AppRoutes.notes);
      // (14 × 0,3 + 16 × 0,2) / 0,5
      expect(find.text('14.80 / 20'), findsOneWidget);
      await app.db.doc('notes/algo_etu').update({'examen': 10});
      await app.stabiliser();
      expect(find.text('12.40 / 20'), findsOneWidget);
    });

    testWidgets('discussion : envoyer, recevoir, rechercher, créer un groupe',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      await app.ouvrir(AppRoutes.chatList);
      await app.toucher(find.text('Promo L2 RSS'));
      expect(find.text('Bonjour à tous'), findsWidgets);
      await tester.enterText(find.byType(TextField), '   ');
      await app.toucher(find.byTooltip('Envoyer'));
      await tester.enterText(find.byType(TextField), 'Salut !');
      await app.toucher(find.byTooltip('Envoyer'));
      expect(find.text('Salut !'), findsOneWidget);
      final messages =
          await app.db.collection('salles/promo_RSS_L2/messages').get();
      expect(messages.docs, hasLength(2));

      await app.toucher(find.byTooltip('Retour'));
      await app.toucher(find.text('Groupe'));
      await tester.enterText(find.byType(TextFormField), 'Révisions algo');
      await app.toucher(find.text('Créer'));
      expect(find.text('Révisions algo'), findsOneWidget);
      await app.toucher(find.byTooltip('Rechercher'));
      await tester.enterText(find.byType(TextField), 'révis');
      await app.stabiliser();
      expect(find.text('Révisions algo'), findsOneWidget);
      expect(find.text('Promo L2 RSS'), findsNothing);
    });

    testWidgets('notifications : compteur, lecture, préférences',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      final avant = app.container.read(unreadCountProvider);
      expect(avant, greaterThan(0));
      await app.ouvrir(AppRoutes.notifications);
      await app.toucher(find.text('Tout lire'));
      expect(app.container.read(unreadCountProvider), 0);
      await app.container
          .read(prefsNotifProvider.notifier)
          .definir(CategorieNotif.devoirs, false);
      await app.stabiliser();
      expect(find.textContaining('TP Tri rapide'), findsNothing);
    });

    testWidgets('simulateur : le curseur change le résultat', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      await app.ouvrir(AppRoutes.simulateur);
      String moyenne() => tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? '')
          .firstWhere((t) => RegExp(r'^\d+\.\d\d$').hasMatch(t));
      final avant = moyenne();
      await tester.drag(find.byType(Slider).first, const Offset(-400, 0));
      await app.stabiliser();
      expect(moyenne(), isNot(avant));
      await app.toucher(find.text('Réinitialiser'));
      expect(moyenne(), avant);
    });
  });

  group('Enseignant', () {
    testWidgets('créer un cours en brouillon puis le publier', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'prof');
      await app.ouvrir(AppRoutes.coursEnseignant);
      await app.toucher(find.text('Créer un cours'));
      await app.toucher(find.text('Brouillon'));
      expect(find.text('Champ obligatoire'), findsWidgets);
      await _choisirListe(app, 'Matière', 'Mathématiques (RSS - L2)');
      await app.saisir('Titre du cours', 'Matrices');
      await app.saisir('Contenu du cours', 'Définition');
      await app.toucher(find.text('Brouillon'));
      expect(app.chemin, AppRoutes.coursEnseignant);
      await app.toucher(find.text('Publier').last);
      await app.toucher(find.widgetWithText(FilledButton, 'Publier'));
      final cours = await app.db
          .collection('cours')
          .where('titre', isEqualTo: 'Matrices')
          .get();
      expect(cours.docs.single['statut'], 'publie');
      expect(cours.docs.single['matiereId'], 'maths');
    });

    testWidgets('quitter une saisie demande confirmation', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'prof');
      await app.ouvrir(AppRoutes.creerCours);
      await app.saisir('Titre du cours', 'Perdu ?');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await app.stabiliser();
      expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
      await app.toucher(find.text('Annuler'));
      expect(app.chemin, AppRoutes.creerCours);
      await app.toucher(find.byTooltip('Retour'));
      await app.toucher(find.widgetWithText(FilledButton, 'Quitter'));
      expect(app.chemin, AppRoutes.dashboardEnseignant);
    });

    testWidgets('publier un devoir pour la bonne promotion', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'prof');
      await app.ouvrir(AppRoutes.creerDevoir);
      await _choisirListe(app, 'Matière', 'Algorithmique (RSS - L2)');
      await app.saisir('Titre du devoir', 'TP 9');
      await app.saisir('Consigne', 'À faire');
      await app.toucher(find.text('Publier le devoir'));
      final d = (await app.db
              .collection('devoirs')
              .where('titre', isEqualTo: 'TP 9')
              .get())
          .docs
          .single;
      expect(d['promoId'], 'RSS_L2');
      final limite = (d['deadline'] as Timestamp).toDate().toUtc();
      // Nouakchott est à l'heure UTC, quel que soit le réglage du téléphone.
      expect((limite.hour, limite.minute), (23, 59));
    });

    testWidgets('notes : barème contrôlé, enregistrement, effacement',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'prof');
      await app.ouvrir('/enseignant/notes/algo');
      final champs = find.byType(TextField);
      expect(champs, findsNWidgets(2));
      await tester.enterText(champs.at(1), '25');
      await app.stabiliser();
      await app.toucher(find.text('Enregistrer 1 note'));
      final annee = app.container.read(anneeEnCoursProvider);
      expect(await app.lire('notes/algo_karim_$annee'), isNull);
      await tester.enterText(champs.at(1), '12,5');
      await tester.enterText(champs.at(0), '');
      await app.stabiliser();
      await app.toucher(find.text('Enregistrer 2 notes'));
      expect((await app.lire('notes/algo_karim_$annee'))!['td'], 12.5);
      final sara = (await app.lire('notes/algo_etu_$annee'))!;
      expect(sara['td'], isNull);
      expect(sara['tp'], 16, reason: 'les autres notes sont conservées');
    });

    testWidgets('appel : absent, justifié, corrigé', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'prof');
      await app.ouvrir('/enseignant/absences/algo');
      Future<List<Map<String, dynamic>>> karim() async => [
            for (final d in (await app.db
                    .collection('absences')
                    .where('etudiantId', isEqualTo: 'karim')
                    .get())
                .docs)
              d.data(),
          ];
      final ligne = find.widgetWithText(SwitchListTile, 'Karim Cherif');
      await app.toucher(ligne);
      await app.toucher(find.text('Absence justifiée'));
      await app.toucher(find.textContaining('Enregistrer ·'));
      expect((await karim()).single['justifiee'], isTrue);
      await app.toucher(ligne);
      await app.toucher(find.textContaining('Enregistrer ·'));
      expect(await karim(), isEmpty);
    });

    testWidgets('corriger un rendu', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'prof');
      await app.ouvrir(AppRoutes.rendus);
      await app.toucher(find.text('Karim Cherif'));
      await app.toucher(find.text('Valider la correction'));
      expect((await app.lire('rendus/tp1_karim'))!['statut'], 'rendu');
      await app.saisir('Note sur 20', '16');
      await app.saisir("Commentaire pour l'étudiant", 'Très bien');
      await app.toucher(find.text('Valider la correction'));
      final r = (await app.lire('rendus/tp1_karim'))!;
      expect((r['statut'], r['note'], r['feedback']),
          ('corrige', 16, 'Très bien'));
      expect(app.chemin, AppRoutes.rendus);
      expect(find.text('À corriger (0)'), findsOneWidget);
    });
  });

  group('Scolarité', () {
    testWidgets('valider un compte', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'admin');
      await app.ouvrir(AppRoutes.utilisateurs);
      await app.toucher(find.widgetWithText(FilledButton, 'Valider'));
      await app.toucher(find.widgetWithText(FilledButton, 'Valider').last);
      expect((await app.lire('members/attente'))!['statut'], 'actif');
    });

    testWidgets('créer un module puis une matière', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'admin');
      await app.ouvrir(AppRoutes.credits);
      await app.toucher(find.text('Module'));
      await app.toucher(find.text('Enregistrer'));
      expect(find.text('Champ obligatoire'), findsOneWidget);
      await app.saisir('Nom du module', 'Systèmes');
      await app.saisir('Crédits du module', '8');
      await app.toucher(find.text('Enregistrer'));
      expect(find.text('Systèmes'), findsOneWidget);
      await app.toucher(find.text('Ajouter une matière'));
      await app.saisir('Nom de la matière', 'Linux');
      await app.saisir('Crédits', '4');
      await _choisirListe(app, 'Enseignant', 'Nadia Morel');
      await app.toucher(find.text('Enregistrer'));
      final m = (await app.db
              .collection('matieres')
              .where('nom', isEqualTo: 'Linux')
              .get())
          .docs
          .single;
      expect((m['enseignantId'], m['promoId'], m['credits']),
          ('prof', 'DSI_L1', 4));
    });

    testWidgets('emploi du temps : horaires contrôlés, publication',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'admin');
      await app.ouvrir(AppRoutes.publierEdt);
      await app.toucher(find.text('Ajouter'));
      await app.saisir('Intitulé', 'Conférence');
      await app.saisir('Salle', 'Amphi');
      await app.toucher(find.text('Ajouter la séance'));
      expect(find.text('Conférence'), findsOneWidget);
      // Une deuxième séance au même horaire est refusée.
      await app.toucher(find.text('Ajouter'));
      await app.saisir('Intitulé', 'Doublon');
      await app.saisir('Salle', 'B');
      await app.toucher(find.text('Ajouter la séance'));
      expect(find.textContaining('chevauche'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await app.stabiliser();
      await app.toucher(find.text("Publier l'emploi du temps"));
      final edt = (await app.lire('edt/DSI_L1'))!;
      expect((edt['creneaux'] as List).single['matiere'], 'Conférence');
    });

    testWidgets('barème : total 100 % exigé', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'admin');
      await app.ouvrir(AppRoutes.configCalcul);
      await tester.drag(find.byType(Slider).first, const Offset(200, 0));
      await app.stabiliser();
      expect(find.textContaining('il doit faire 100 %'), findsOneWidget);
      await tester.scrollUntilVisible(find.byType(GradientButton), 300,
          scrollable: find.byType(Scrollable).first);
      final bouton = tester.widget<GradientButton>(find.byType(GradientButton));
      expect(bouton.onPressed, isNull);
    });

    testWidgets('publier les résultats d\'une promotion', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'admin');
      await app.ouvrir(AppRoutes.publierResultats);
      await _choisirListe(app, 'Promotion', 'RSS - L2');
      expect(find.textContaining('dossiers avec des notes manquantes'),
          findsOneWidget);
      await app.toucher(
          find.widgetWithText(GradientButton, 'Publier les résultats'));
      expect(find.textContaining('incomplets'), findsOneWidget);
      await app.toucher(find.widgetWithText(FilledButton, 'Publier'));
      final publies = await app.db
          .collection('resultats')
          .where('semestre', isEqualTo: 'S1')
          .get();
      expect(publies.docs, hasLength(2));
      expect(publies.docs.every((d) => d['publie'] == true), isTrue);
    });
  });

  group('Robustesse', () {
    testWidgets('un double appui n\'ouvre l\'écran qu\'une fois',
        (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      await app.ouvrir(AppRoutes.matieres);
      final carte = find.text('Algorithmique');
      await tester.tap(carte);
      await tester.tap(carte, warnIfMissed: false);
      await app.stabiliser();
      expect(app.chemin, '/etudiant/matieres/algo');
      await tester.binding.handlePopRoute();
      await app.stabiliser();
      expect(app.chemin, AppRoutes.matieres);
    });

    testWidgets('erreur serveur : message clair et « Réessayer »',
        (tester) async {
      var essais = 0;
      final app = await AppTest.lancer(tester, uid: 'etu', overrides: [
        mesMatieresProvider.overrideWith((ref) {
          essais++;
          return Stream.error(FirebaseException(
              plugin: 'firestore', code: 'permission-denied'));
        }),
      ]);
      await app.ouvrir(AppRoutes.matieres);
      expect(find.text('Chargement impossible'), findsOneWidget);
      expect(find.textContaining('FirebaseException'), findsNothing);
      final avant = essais;
      await app.toucher(find.text('Réessayer'));
      expect(essais, greaterThan(avant));
    });

    testWidgets('session expirée : retour à la connexion', (tester) async {
      final auth = session('etu');
      final app = await AppTest.lancer(tester, auth: auth);
      await app.ouvrir(AppRoutes.notes);
      await auth.signOut();
      await app.stabiliser();
      expect(app.chemin, AppRoutes.login);
    });

    testWidgets('thème et langue conservés au redémarrage', (tester) async {
      final app = await AppTest.lancer(tester, uid: 'etu');
      await app.container.read(themeProvider.notifier).toggle();
      await app.container.read(localeProvider.notifier).setLocale('ar');
      await app.stabiliser();
      expect(tester.takeException(), isNull);
      expect(Directionality.of(tester.element(find.byType(Scaffold).first)),
          TextDirection.rtl);
      final prefs = await SharedPreferences.getInstance();
      expect((prefs.getString('theme_mode'), prefs.getString('locale')),
          ('dark', 'ar'));
      final redemarre = ProviderContainer();
      addTearDown(redemarre.dispose);
      await redemarre.read(themeProvider.notifier).init();
      expect(redemarre.read(themeProvider), ThemeMode.dark);
    });
  });
}

Future<void> _inscrire(AppTest app) async {
  await app.saisir('Prénom', 'Lou');
  await app.saisir('Nom', 'Nouveau');
  await app.saisir('Adresse email', 'lou@unitrack.test');
  await app.saisir('Mot de passe', 'demo1234');
  await app.saisir('Confirmer le mot de passe', 'demo1234');
  await app.toucher(find.text('Créer mon compte'));
}

Future<void> _choisirListe(AppTest app, String label, String choix) async {
  await app.toucher(find.ancestor(
    of: find.text(label),
    matching: find.byType(InputDecorator),
  ));
  await app.toucher(find.text(choix).hitTestable().last);
}
