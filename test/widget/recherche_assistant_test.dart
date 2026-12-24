import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/recherche_provider.dart';
import 'package:uni_track/features/auth/providers/session_provider.dart';
import 'package:uni_track/services/recherche/encodeur.dart';
import 'package:uni_track/services/recherche/passage.dart';

import '../aide.dart';

const _base = 'https://firebasestorage.googleapis.com/v0/b/x/o/cours%2Falgo%2F';
const _pdf = '${_base}arbres.pdf?alt=media';
const _scan = '${_base}scan.pdf?alt=media';
const _image = '${_base}schema.png?alt=media';

/// Vecteur sur deux axes : « graphe » d'un côté, le reste de l'autre.
class _Encodeur implements EncodeurTexte {
  @override
  Future<Float32List> passage(String t) async =>
      Float32List.fromList(t.contains('sommets') ? [1, 0] : [0, 1]);
  @override
  Future<Float32List> question(String t) =>
      passage(t.replaceAll('réseau d\'amis', 'sommets'));
  @override
  Future<void> fermer() async {}
}

class _Modele implements ModeleTelechargeable {
  bool installe = false, echec = false;
  @override
  bool get disponible => true;
  @override
  int get octets => 123400000;
  @override
  Future<bool> estInstalle() async => installe;
  @override
  Stream<double> installer() async* {
    yield 0.4;
    if (echec) throw const FormatException('Empreinte du modèle incorrecte');
    installe = true;
    yield 1;
  }

  @override
  Future<void> supprimer() async => installe = false;
  @override
  Future<EncodeurTexte> ouvrir() async => _Encodeur();
}

void main() {
  late List<String> telecharges;
  late _Modele modele;

  List<Override> remplacements() => [
        telechargeurProvider.overrideWithValue((url) async {
          telecharges.add(url);
          return utf8.encode(url);
        }),
        extracteurProvider.overrideWithValue(
            (octets) async => utf8.decode(octets).contains('scan')
                ? ['', '']
                : [
                    'Chapitre 4 Les arbres\nUn arbre AVL reste équilibré grâce aux rotations simples ou doubles.',
                    'Chapitre 5 Les graphes\nUn graphe relie des sommets par des arêtes orientées ou non.',
                  ]),
        modeleE5Provider.overrideWithValue(modele),
      ];

  Future<FakeFirebaseFirestore> base() async {
    final db = await baseDemo();
    await db.doc('cours/c1').update({
      'fichiers': [_pdf, _scan, _image]
    });
    // Autre promotion : jamais accessible à l'étudiante.
    await db.doc('matieres/reseaux').set({
      'nom': 'Réseaux',
      'moduleId': 'info',
      'enseignantId': 'prof2',
      'promoId': 'RSS_L3',
      'semestre': 'S1',
      'credits': 4,
      'coefficient': 2,
      'aTP': false,
      'statut': 'active',
    });
    await db.doc('cours/secret').set({
      'matiereId': 'reseaux',
      'enseignantId': 'prof2',
      'titre': 'Routage de troisième année',
      'contenu': 'Un arbre couvrant évite les boucles.',
      'fichiers': <String>[],
      'statut': 'publie',
      'createdAt': dans(-1),
    });
    return db;
  }

  Future<AppTest> lancer(WidgetTester tester, String uid) async =>
      AppTest.lancer(tester,
          uid: uid, db: await base(), overrides: remplacements());

  Future<void> chercher(AppTest app, String question) async {
    await app.saisir('Notion, question ou titre', question);
    await app.stabiliser();
  }

  setUp(() {
    telecharges = [];
    modele = _Modele();
  });

  testWidgets('recherche : page citée, document scanné signalé, droits',
      (tester) async {
    final app = await lancer(tester, 'etu');
    await app.ouvrir(AppRoutes.recherche);
    expect(find.text('Cherchez dans vos contenus'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('schema.png'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.textContaining('document scanné non indexé'), findsOneWidget);
    expect(find.textContaining('format non pris en charge'), findsOneWidget);
    expect(telecharges, unorderedEquals([_pdf, _scan]));

    await chercher(app, 'arbres');
    expect(find.textContaining('page 1'), findsOneWidget);
    // Ni autre promotion, ni brouillon, ni message de discussion.
    expect(find.textContaining('Routage'), findsNothing);
    await chercher(app, 'brouillon');
    expect(find.text('Aucun résultat'), findsOneWidget);
    await chercher(app, 'bonjour');
    expect(find.text('Aucun résultat'), findsOneWidget);

    // Le devoir et le cours se filtrent, puis l'original s'ouvre.
    await chercher(app, 'tri rapide');
    await app.toucher(find.text('TP Tri rapide'));
    expect(find.text('Ouvrir le devoir'), findsOneWidget);
    await app.toucher(find.text('Ouvrir le devoir'));
    expect(app.chemin, '/etudiant/devoirs/tp1/rendu');
  });

  testWidgets('enseignant : ses cours, brouillons compris, pas ceux des autres',
      (tester) async {
    final app = await lancer(tester, 'prof');
    await app.ouvrir(AppRoutes.rechercheEnseignant);
    await chercher(app, 'brouillon');
    expect(find.textContaining('Chapitre 2 brouillon'), findsWidgets);
    await chercher(app, 'couvrant');
    expect(find.text('Aucun résultat'), findsOneWidget);
  });

  testWidgets('cours retiré ou déconnexion : plus rien en mémoire',
      (tester) async {
    final app = await lancer(tester, 'etu');
    await app.ouvrir(AppRoutes.recherche);
    await chercher(app, 'arbre');
    final cache = app.container.read(cacheDocumentsProvider);
    expect(cache.documents, isNotEmpty);

    await app.db.doc('cours/c1').update({'statut': 'brouillon'});
    await app.stabiliser();
    expect(cache.documents, isEmpty);
    expect(find.text('Aucun résultat'), findsOneWidget);

    await app.db.doc('cours/c1').update({'statut': 'publie'});
    await app.stabiliser();
    expect(cache.documents, isNotEmpty);
    unawaited(app.container.read(authServiceProvider).logout());
    await app.stabiliser();
    expect(cache.documents, isEmpty);
    expect(app.container.read(cacheDocumentsProvider).documents, isEmpty);
  });

  testWidgets('recherche par le sens : installation, résultat, suppression',
      (tester) async {
    final app = await lancer(tester, 'etu');
    await app.ouvrir(AppRoutes.settings);
    final interrupteur =
        find.widgetWithText(SwitchListTile, 'Recherche par le sens');

    await tester.scrollUntilVisible(interrupteur, 200);
    modele.echec = true;
    await app.toucher(interrupteur);
    await app.toucher(find.text('Annuler'));
    expect(modele.installe, isFalse);
    await app.toucher(interrupteur);
    await app.toucher(find.text('Télécharger'));
    expect(find.textContaining('Téléchargement interrompu.'), findsOneWidget);
    expect(app.container.read(experimentalProvider).sens, isFalse);
    await tester.pump(const Duration(seconds: 8));
    await app.stabiliser();

    modele.echec = false;
    await app.toucher(interrupteur);
    await app.toucher(find.text('Télécharger'));
    expect(app.container.read(experimentalProvider).sens, isTrue);

    await app.ouvrir(AppRoutes.recherche);
    await chercher(app, 'réseau d\'amis');
    expect(find.textContaining('page 2'), findsOneWidget);
    expect(find.text('Proche par le sens'), findsWidgets);

    await app.ouvrir(AppRoutes.settings);
    await tester.scrollUntilVisible(find.text('Supprimer le modèle'), 200,
        scrollable: find.byType(Scrollable).last);
    await app.toucher(find.text('Supprimer le modèle'));
    expect(modele.installe, isFalse);
    expect(app.container.read(experimentalProvider).sens, isFalse);
  });

  testWidgets('assistant : réponse citée, réponse absente, quiz corrigé',
      (tester) async {
    final app = await lancer(tester, 'etu');
    await app.ouvrir(AppRoutes.assistant);
    await app.saisir('Votre question sur un cours',
        'Comment un arbre AVL reste-t-il équilibré ?');
    await app.toucher(find.byTooltip('Demander'));
    expect(find.textContaining('rotations simples'), findsWidgets);
    expect(find.textContaining('page 1'), findsOneWidget);
    expect(find.text('Extraits recopiés de vos cours.'), findsOneWidget);

    // La consigne d'un devoir ne sert pas de cours.
    for (final q in ['Implémentez le tri rapide', 'Quelle est ma moyenne ?']) {
      await app.saisir('Votre question sur un cours', q);
      await app.toucher(find.byTooltip('Demander'));
      expect(find.text('Réponse absente de vos cours'), findsOneWidget);
    }

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await app.stabiliser();
    await app.toucher(find.text('Quiz'));
    await app.toucher(find.text('Cours ou document'));
    await app.toucher(find.textContaining('arbres.pdf').last);
    await app.toucher(find.text('Créer le quiz'));
    expect(find.text('Question 1'), findsOneWidget);
    final choix = find.descendant(
        of: find.byType(ListView), matching: find.byType(OutlinedButton));
    await app.toucher(choix);
    expect(find.text('Voir dans le cours'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await app.stabiliser();
    await app.toucher(find.text('Fiche'));
    await app.toucher(find.text('Créer la fiche'));
    expect(find.textContaining('Un graphe relie'), findsOneWidget);
  });

  testWidgets('assistant désactivé : l\'entrée disparaît', (tester) async {
    final app = await lancer(tester, 'etu');
    expect(find.text('Assistant de révision'), findsWidgets);
    await app.container
        .read(experimentalProvider.notifier)
        .definir(assistant: false);
    await app.stabiliser();
    expect(find.text('Assistant de révision'), findsNothing);
    await app.ouvrir(AppRoutes.assistant);
    expect(find.text('Assistant désactivé'), findsOneWidget);
  });

  test('un passage garde sa source', () {
    const s = SourceTexte(
        id: 'x',
        titre: 'T',
        matiereId: 'm',
        matiere: 'M',
        type: TypeSource.cours,
        route: '/');
    expect(const Passage(s, 'texte', section: 'S').contexte, 'T. S. texte');
  });
}
