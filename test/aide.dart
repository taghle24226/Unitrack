import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uni_track/app.dart';
import 'package:uni_track/core/providers/firebase_providers.dart';
import 'package:uni_track/core/router.dart';

const rss = 'RSS - Réseau Système Sécurité';

/// Le 1er lundi de la semaine en cours, pour des séances toujours passées.
Map<String, Object?> _compte(
  String uid,
  String prenom,
  String nom,
  String role, {
  String filiere = '',
  String niveau = '',
  bool valide = true,
}) =>
    {
      'uid': uid,
      'email': '$uid@unitrack.test',
      'prenom': prenom,
      'nom': nom,
      'role': role,
      'filiere': filiere,
      'niveau': niveau,
      'matieres': <String>[],
      'compteValide': valide,
      'createdAt': Timestamp.fromDate(DateTime(2025, 9)),
    };

Timestamp dans(int jours) =>
    Timestamp.fromDate(DateTime.now().add(Duration(days: jours)));

/// Base en mémoire contenant une promotion fictive.
Future<FakeFirebaseFirestore> baseDemo() async {
  final db = FakeFirebaseFirestore();
  Map<String, Object?> matiere(
          String nom, String prof, int cr, int coef, bool tp) =>
      {
        'nom': nom,
        'moduleId': 'info',
        'enseignantId': prof,
        'enseignantNom': 'Nadia Morel',
        'promoId': 'RSS_L2',
        'semestre': 'S1',
        'credits': cr,
        'coefficient': coef,
        'aTP': tp,
        'statut': 'active',
      };
  Map<String, Object?> creneau(int jour, String type) => {
        'jour': jour,
        'heure': '08:30',
        'fin': '10:00',
        'matiere': 'Algorithmique',
        'matiereId': 'algo',
        'salle': 'Labo 1',
        'type': type,
        'colorIdx': 0,
      };
  final docs = <String, Map<String, Object?>>{
    'utilisateurs/etu': _compte('etu', 'Sara', 'Benali', 'etudiant',
        filiere: rss, niveau: 'L2'),
    'utilisateurs/karim': _compte('karim', 'Karim', 'Cherif', 'etudiant',
        filiere: rss, niveau: 'L2'),
    'utilisateurs/neuf': _compte('neuf', 'Lina', 'Djebbar', 'etudiant'),
    'utilisateurs/prof': _compte('prof', 'Nadia', 'Morel', 'enseignant'),
    'utilisateurs/admin': _compte('admin', 'Claire', 'Dubois', 'scolarite'),
    'utilisateurs/attente':
        _compte('attente', 'Omar', 'Lefevre', 'enseignant', valide: false),
    'modules/info': {
      'nom': 'Informatique',
      'couleur': '#4F6EF7',
      'filiere': 'RSS',
      'niveau': 'L2',
      'semestre': 'S1',
      'creditsTotal': 10,
    },
    'matieres/algo': matiere('Algorithmique', 'prof', 6, 3, true),
    'matieres/maths': matiere('Mathématiques', 'prof', 4, 1, false),
    'cours/c1': {
      'matiereId': 'algo',
      'enseignantId': 'prof',
      'titre': 'Chapitre 1',
      'contenu': 'Notation O',
      'fichiers': <String>[],
      'statut': 'publie',
      'createdAt': dans(-3),
    },
    'cours/c2': {
      'matiereId': 'algo',
      'enseignantId': 'prof',
      'titre': 'Chapitre 2 brouillon',
      'contenu': 'À finir',
      'fichiers': <String>[],
      'statut': 'brouillon',
      'createdAt': dans(-1),
    },
    'devoirs/tp1': {
      'matiereId': 'algo',
      'coursId': '',
      'enseignantId': 'prof',
      'promoId': 'RSS_L2',
      'titre': 'TP Tri rapide',
      'consigne': 'Implémentez le tri rapide.',
      'deadline': dans(1),
      'typeNote': 'tp',
      'createdAt': dans(-2),
    },
    'rendus/tp1_karim': {
      'devoirId': 'tp1',
      'etudiantId': 'karim',
      'texte': 'Mon tri',
      'statut': 'rendu',
      'rendusAt': dans(-1),
      'enseignantId': 'prof',
      'matiereId': 'algo',
      'etudiantNom': 'Karim Cherif',
      'devoirTitre': 'TP Tri rapide',
    },
    'notes/algo_etu': {
      'etudiantId': 'etu',
      'matiereId': 'algo',
      'td': 14,
      'tp': 16,
      'updatedAt': dans(-4),
    },
    'absences/a1': {
      'etudiantId': 'etu',
      'matiereId': 'algo',
      'date': dans(-7),
      'justifiee': true,
    },
    'edt/RSS_L2': {
      'filiere': 'RSS',
      'niveau': 'L2',
      'version': 1,
      'estActuelle': true,
      'publieAt': dans(-9),
      'semaineDu': dans(-9),
      'creneaux': [
        for (var j = 0; j < 5; j++) creneau(j, j.isEven ? 'TD' : 'TP'),
      ],
    },
    'resultats/2024-2025_S2_etu': {
      'etudiantId': 'etu',
      'semestre': 'S2',
      'anneeUniv': '2024-2025',
      'moyenneGenerale': 13.42,
      'mention': 'Assez Bien',
      'statut': 'Admis',
      'publie': true,
      'verrouille': true,
      'credits': 30,
      'publieAt': dans(-150),
      'lignes': [
        {
          'matiere': 'Programmation C',
          'coefficient': 3,
          'credits': 30,
          'td': 14,
          'tp': null,
          'exam': 13,
          'moyenne': 13.42,
          'absences': 0,
        },
      ],
    },
    'salles/promo_RSS_L2': {
      'nom': 'Promo L2 RSS',
      'type': 'promo',
      'filiere': 'RSS',
      'niveau': 'L2',
      'membres': <String>[],
      'accesNiveauxRequis': <String>[],
      'dernierMessage': 'Bonjour à tous',
      'dernierMessageAt': dans(-1),
      'dernierAuteurId': 'karim',
    },
    'salles/promo_RSS_L2/messages/m1': {
      'salleId': 'promo_RSS_L2',
      'auteurId': 'karim',
      'auteurNom': 'Karim Cherif',
      'texte': 'Bonjour à tous',
      'epingle': false,
      'envoieAt': dans(-1),
    },
  };
  for (final MapEntry(key: chemin, value: donnees) in docs.entries) {
    await db.doc(chemin).set(donnees);
  }
  return db;
}

MockFirebaseAuth session(String? uid, {bool connecte = true}) =>
    MockFirebaseAuth(
      signedIn: uid != null && connecte,
      mockUser:
          MockUser(uid: uid ?? 'etu', email: '${uid ?? 'etu'}@unitrack.test'),
    );

bool _polices = false;

/// Charge les vraies polices : la police de test de Flutter, bien plus large,
/// signalerait des débordements qui n'existent pas.
Future<void> chargerPolices() async {
  if (_polices) return;
  _polices = true;
  Future<ByteData> lire(String chemin) async =>
      ByteData.sublistView(await File(chemin).readAsBytes());
  await (FontLoader('Roboto')
        ..addFont(lire('assets/fonts/Roboto-Regular.ttf'))
        ..addFont(lire('assets/fonts/Roboto-Bold.ttf')))
      .load();
  await (FontLoader('NotoSansArabic')
        ..addFont(lire('assets/fonts/NotoSansArabic-Regular.ttf'))
        ..addFont(lire('assets/fonts/NotoSansArabic-Bold.ttf')))
      .load();
}

/// Application réelle (routeur, thème, écrans) sur une base en mémoire.
class AppTest {
  final WidgetTester tester;
  final ProviderContainer container;
  final FakeFirebaseFirestore db;
  AppTest(this.tester, this.container, this.db);

  static Future<AppTest> lancer(
    WidgetTester tester, {
    String? uid,
    MockFirebaseAuth? auth,
    FakeFirebaseFirestore? db,
    Size taille = const Size(390, 844),
    double echelleTexte = 1,
    List<Override> overrides = const [],
    bool attendre = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(chargerPolices);
    tester.view.physicalSize = taille * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = echelleTexte;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final base = db ?? await baseDemo();
    final container = ProviderContainer(overrides: [
      firebaseAuthProvider.overrideWithValue(auth ?? session(uid)),
      firestoreProvider.overrideWithValue(base),
      ...overrides,
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const UniTrackApp(),
    ));
    // Démonté avant le conteneur, pour fermer les flux proprement.
    addTearDown(container.dispose);
    final app = AppTest(tester, container, base);
    if (attendre) await app.stabiliser();
    return app;
  }

  Future<void> stabiliser() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> ouvrir(String chemin) async {
    container.read(routerProvider).push(chemin);
    await stabiliser();
  }

  String get chemin {
    final config =
        container.read(routerProvider).routerDelegate.currentConfiguration;
    return config.last.matchedLocation;
  }

  Future<void> toucher(Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pump();
    await tester.tap(f.first);
    await stabiliser();
  }

  Future<void> saisir(String label, String texte) async {
    final champ = find.widgetWithText(TextField, label);
    await tester.ensureVisible(champ.first);
    await tester.enterText(champ.first, texte);
    await tester.pump();
  }

  Future<Map<String, dynamic>?> lire(String chemin) async =>
      (await db.doc(chemin).get()).data();
}
