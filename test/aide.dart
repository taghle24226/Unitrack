import 'dart:convert';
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
import 'package:uni_track/features/auth/providers/session_provider.dart';
import 'package:uni_track/services/backend.dart';

/// Établissement ouvert dans les tests.
const uniA = 'uni-a';

Map<String, Object?> _membre(
  String uid,
  String prenom,
  String nom,
  List<String> roles, {
  String filiere = '',
  String niveau = '',
  String statut = 'actif',
  String etablissement = 'Université des Dunes',
}) =>
    {
      'uid': uid,
      'email': '$uid@unitrack.test',
      'emailVerifie': true,
      'etablissement': etablissement,
      'prenom': prenom,
      'nom': nom,
      'roles': roles,
      'droits': <String>[],
      'campus': <String>[],
      'classes': <String>[],
      'statut': statut,
      'filiere': filiere,
      'niveau': niveau,
      'promoId': filiere.isEmpty ? '' : '${filiere}_$niveau',
      'cibles': [if (filiere.isNotEmpty) '${filiere}_$niveau'],
      'matricule': roles.contains('etudiant') ? 'A-$uid' : '',
      'createdAt': Timestamp.fromDate(DateTime(2025, 9)),
    };

Map<String, Object?> etablissementDemo(String nom, String sigle) => {
      'nom': nom,
      'sigle': sigle,
      'pays': 'Mauritanie',
      'ville': 'Nouakchott',
      'langue': 'fr',
      'devise': 'MRU',
      'etat': 'actif',
      'acces': 'complet',
      'contratId': 'k1',
      'code': 'DUNES234',
      'modules': <String>[],
      'quotas': {'etudiants': 500, 'campus': 1},
      'inscriptionEtudiants': 'validation',
      'fraisActifs': false,
      'calendrier': {
        'fuseau': 'Africa/Nouakchott',
        'joursOuvres': [0, 1, 2, 3, 4],
        'debutAnnee': '09-01',
        'semestres': [
          {'code': 'S1', 'debut': '09-01', 'fin': '01-31'},
          {'code': 'S2', 'debut': '02-01', 'fin': '06-30'},
        ],
        'feries': <Object>[],
      },
      'demonstration': true,
    };

/// Base en mémoire. [doc] et [collection] désignent les données de
/// l'établissement ouvert ; [racine] donne accès à tout le reste.
class BaseDemo {
  final FakeFirebaseFirestore racine;
  final String institution;
  const BaseDemo(this.racine, [this.institution = uniA]);

  DocumentReference<Map<String, dynamic>> doc(String chemin) =>
      racine.doc('institutions/$institution/$chemin');
  CollectionReference<Map<String, dynamic>> collection(String chemin) =>
      racine.collection('institutions/$institution/$chemin');
}

/// Serveur simulé : note chaque appel. Les opérations réelles sont testées sur
/// les émulateurs (firebase_tests/plateforme.test.mjs).
class BackendTest implements Backend {
  final BaseDemo base;
  final appels = <(String, Map<String, Object?>)>[];

  /// Réponse ou refus propre à un test.
  Map<String, dynamic>? Function(String, Map<String, Object?>)? repondre;
  BackendTest(this.base);

  @override
  Future<Map<String, dynamic>> appeler(String action,
      [Map<String, Object?> donnees = const {}]) async {
    appels.add((action, donnees));
    final propre = repondre?.call(action, donnees);
    if (propre != null) return propre;
    switch (action) {
      case 'membre.statut':
        await base
            .doc('members/${donnees['uid']}')
            .update({'statut': donnees['statut']});
      case 'public.etablissement':
        return {
          'nom': 'Université des Dunes',
          'ville': 'Nouakchott',
          'filieres': [
            {
              'code': 'RSS',
              'nom': 'Réseaux',
              'niveaux': ['L1', 'L2']
            },
          ],
        };
      case 'fichier.ouvrir':
        return {'billet': 'b1'};
    }
    return {};
  }

  @override
  Uri lien(String billet) =>
      Uri.parse('https://exemple.test/fichier?billet=$billet');
}

Timestamp dans(int jours) =>
    Timestamp.fromDate(DateTime.now().add(Duration(days: jours)));

/// Base en mémoire contenant une promotion fictive.
Future<BaseDemo> baseDemo() async {
  final racine = FakeFirebaseFirestore();
  final db = BaseDemo(racine);
  await racine
      .doc('institutions/$uniA')
      .set(etablissementDemo('Université des Dunes', 'UDD'));
  for (final (uid, prenom, nom) in [
    ('etu', 'Sara', 'Benali'),
    ('karim', 'Karim', 'Cherif'),
    ('neuf', 'Lina', 'Djebbar'),
    ('prof', 'Nadia', 'Morel'),
    ('admin', 'Claire', 'Dubois'),
    ('attente', 'Omar', 'Lefevre'),
    ('libre', 'Yanis', 'Sans-Espace'),
  ]) {
    await racine
        .doc('users/$uid')
        .set({'prenom': prenom, 'nom': nom, 'email': '$uid@unitrack.test'});
  }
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
    'members/etu': _membre('etu', 'Sara', 'Benali', ['etudiant'],
        filiere: 'RSS', niveau: 'L2'),
    'members/karim': _membre('karim', 'Karim', 'Cherif', ['etudiant'],
        filiere: 'RSS', niveau: 'L2'),
    'members/neuf': _membre('neuf', 'Lina', 'Djebbar', ['etudiant']),
    'members/prof': _membre('prof', 'Nadia', 'Morel', ['enseignant']),
    'members/admin':
        _membre('admin', 'Claire', 'Dubois', ['administrateur', 'scolarite']),
    'members/attente': _membre('attente', 'Omar', 'Lefevre', ['enseignant'],
        statut: 'enAttente'),
    for (final (code, nom, niveaux) in const [
      ('DSI', 'Développement', ['L1', 'L2', 'L3']),
      ('RSS', 'Réseaux', ['L1', 'L2', 'L3']),
    ])
      'filieres/$code': {
        'code': code,
        'nom': nom,
        'niveaux': niveaux,
        'active': true,
        'campusId': '',
      },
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
      'cible': 'RSS_L2',
      'classeId': '',
      'titre': 'Chapitre 1',
      'contenu': 'Notation O',
      'fichiers': <String>[],
      'statut': 'publie',
      'createdAt': dans(-3),
    },
    'cours/c2': {
      'matiereId': 'algo',
      'enseignantId': 'prof',
      'cible': 'RSS_L2',
      'classeId': '',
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
      'cible': 'RSS_L2',
      'classeId': '',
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

MockFirebaseAuth session(String? uid,
        {bool connecte = true, bool secondFacteur = false}) =>
    MockFirebaseAuth(
      signedIn: uid != null && connecte,
      mockUser: MockUser(
        uid: uid ?? 'etu',
        email: '${uid ?? 'etu'}@unitrack.test',
        customClaim: secondFacteur
            ? {
                'firebase': {'sign_in_second_factor': 'phone'}
              }
            : null,
      ),
    );

/// Deux universités fictives, telles que le serveur les a produites : fichier
/// écrit par `FIGER=… node --test plateforme.test.mjs` sur les émulateurs.
class Universites {
  final String a, b, demande;
  final BaseDemo base;
  final Map<String, dynamic> reponses;
  const Universites(this.a, this.b, this.demande, this.base, this.reponses);

  static Future<Universites> charger() async {
    final f =
        jsonDecode(File('test/donnees/plateforme.json').readAsStringSync())
            as Map;
    Object? lire(Object? v) => switch (v) {
          {r'$date': final int ms} => Timestamp.fromMillisecondsSinceEpoch(ms),
          final Map m => {
              for (final e in m.entries) e.key as String: lire(e.value),
            },
          final List l => [for (final x in l) lire(x)],
          _ => v,
        };
    final racine = FakeFirebaseFirestore();
    for (final e in (f['base'] as Map).entries) {
      await racine
          .doc(e.key as String)
          .set(lire(e.value)! as Map<String, dynamic>);
    }
    final a = f['instA'] as String;
    return Universites(a, f['instB'] as String, f['demande'] as String,
        BaseDemo(racine, a), (f['reponses'] as Map).cast());
  }

  /// Identifiant du premier document d'une collection de A.
  Future<String> premier(String collection) async =>
      (await base.collection(collection).get()).docs.first.id;
}

/// Trois universités, une offre, des échanges et une mission, produits par le
/// vrai serveur (firebase_tests/figer_reseau.mjs). Les dates sont décalées de
/// semaines entières : le jeu ne vieillit pas et les jours restent justes.
class Reseau {
  final Map<String, String> ids;
  final BaseDemo base;
  final Map<String, dynamic> reponses;
  const Reseau(this.ids, this.base, this.reponses);

  static Future<Reseau> charger() async {
    final f = jsonDecode(File('test/donnees/reseau.json').readAsStringSync())
        as Map<String, dynamic>;
    final semaines =
        DateTime.now().difference(DateTime.parse(f['jour'] as String)).inDays ~/
            7;
    final ecart = Duration(days: semaines * 7);
    final date = RegExp(r'^\d{4}-\d{2}-\d{2}');
    String jour(String s) => s.replaceFirstMapped(
        date,
        (m) => DateTime.parse('${m[0]}T00:00:00Z')
            .add(ecart)
            .toIso8601String()
            .substring(0, 10));
    Object? lire(Object? v) => switch (v) {
          {r'$date': final int ms} =>
            Timestamp.fromMillisecondsSinceEpoch(ms + ecart.inMilliseconds),
          final Map m => {
              for (final e in m.entries) jour(e.key as String): lire(e.value),
            },
          final List l => [for (final x in l) lire(x)],
          final String s => jour(s),
          _ => v,
        };
    final racine = FakeFirebaseFirestore();
    for (final e in (f['base'] as Map).entries) {
      final chemin = (e.key as String).split('/').map(jour).join('/');
      await racine.doc(chemin).set(lire(e.value)! as Map<String, dynamic>);
    }
    return Reseau((lire(f['ids'])! as Map).cast(), BaseDemo(racine, 'b'),
        (f['reponses'] as Map).map((k, v) => MapEntry(k as String, lire(v))));
  }

  /// Réponse figée pour [uid], l'action et l'élément visé.
  Map<String, dynamic>? repondre(
      String uid, String action, Map<String, Object?> d) {
    final id = d['id'] ?? d['filId'] ?? '';
    final r = reponses['$uid|$action|$id'] as Map?;
    return r?.cast<String, dynamic>();
  }
}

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
  final BaseDemo db;
  final BackendTest serveur;
  AppTest(this.tester, this.container, this.db, this.serveur);

  static Future<AppTest> lancer(
    WidgetTester tester, {
    String? uid,
    MockFirebaseAuth? auth,
    BaseDemo? db,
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
    final serveur = BackendTest(base);
    final container = ProviderContainer(overrides: [
      firebaseAuthProvider.overrideWithValue(auth ?? session(uid)),
      firestoreProvider.overrideWithValue(base.racine),
      backendProvider.overrideWithValue(serveur),
      ...overrides,
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const UniTrackApp(),
    ));
    // Démonté avant le conteneur, pour fermer les flux proprement.
    addTearDown(container.dispose);
    final app = AppTest(tester, container, base, serveur);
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

  /// Change une fiche de membre, comme le ferait le serveur. La base simulée ne
  /// suit pas les requêtes de groupe en direct : on les relit.
  Future<void> modifierMembre(String uid, Map<String, Object?> donnees) async {
    await db.doc('members/$uid').update(donnees);
    relireSession(tester.element(find.byType(UniTrackApp)) as WidgetRef);
    await stabiliser();
  }

  Future<Map<String, dynamic>?> lire(String chemin) async =>
      (await db.doc(chemin).get()).data();
}
