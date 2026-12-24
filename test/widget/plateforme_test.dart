import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/providers/settings_provider.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/features/auth/providers/session_provider.dart';
import 'package:uni_track/models/user_model.dart';

import '../aide.dart';

/// Console du propriétaire, administration et classes, sur les données que le
/// serveur a réellement produites pour deux universités fictives.
Future<AppTest> _ouvrir(WidgetTester tester, Universites u, String? uid,
    {Size taille = const Size(390, 844), double echelle = 1}) async {
  final app = await AppTest.lancer(tester,
      auth: session(uid, secondFacteur: uid == 'pdg'),
      db: u.base,
      taille: taille,
      echelleTexte: echelle);
  app.serveur.repondre =
      (action, _) => (u.reponses[action] as Map?)?.cast<String, dynamic>();
  return app;
}

/// Écrans de chaque personne. Aucun ne peut rester sans données de test.
Future<Map<String?, List<String>>> _routes(Universites u) async {
  final facture =
      (await u.base.racine.collection('plateforme/v1/factures').get())
          .docs
          .first
          .id;
  final classe = await u.premier('classes');
  final ticket = await u.premier('tickets');
  return {
    null: [
      AppRoutes.offres,
      AppRoutes.suiviDemande,
      AppRoutes.candidature,
      AppRoutes.verifier,
    ],
    'pdg': [
      AppRoutes.console,
      AppRoutes.consoleEtablissements,
      '/platform/etablissements/${u.a}',
      AppRoutes.consoleOffres,
      '/platform/offres/demandes/${u.demande}',
      AppRoutes.consoleFacturation,
      '/platform/facturation/$facture',
      AppRoutes.consoleAssistance,
      '/platform/assistance/${u.a}/$ticket',
      AppRoutes.consoleParametres,
    ],
    'directionA': [
      AppRoutes.dashboardScolarite,
      AppRoutes.etudiantsScolarite,
      '${AppRoutes.etudiantsScolarite}/import',
      '${AppRoutes.etudiantsScolarite}/M1',
      AppRoutes.candidatures,
      AppRoutes.structure,
      AppRoutes.examens,
      AppRoutes.charge,
      AppRoutes.classesScolarite,
      '${AppRoutes.classesScolarite}/$classe',
      AppRoutes.documents,
      AppRoutes.reclamations,
      AppRoutes.frais,
      AppRoutes.parametres,
      AppRoutes.demarrage,
      AppRoutes.abonnement,
      AppRoutes.assistance,
      '${AppRoutes.assistance}/$ticket',
      AppRoutes.export,
      AppRoutes.utilisateurs,
      AppRoutes.statistiques,
    ],
    'prof': [
      AppRoutes.dashboardEnseignant,
      AppRoutes.classesEnseignant,
      '${AppRoutes.classesEnseignant}/$classe',
      '${AppRoutes.classesEnseignant}/$classe/qcm',
      '${AppRoutes.creerCours}?classe=$classe',
      '${AppRoutes.creerDevoir}?classe=$classe',
      '/enseignant/rendus/tp1_sara',
    ],
    'sara': [
      AppRoutes.dashboardEtudiant,
      AppRoutes.classesEtudiant,
      '${AppRoutes.classesEtudiant}/$classe',
      AppRoutes.demarches,
      '/etudiant/devoirs/tp1/rendu',
      '/etudiant/devoirs/qcm1/rendu',
    ],
  };
}

Future<Universites> _donnees() async {
  final u = await Universites.charger();
  // Une seule personne parcourt toutes les pages d'administration.
  await u.base.doc('members/directionA').update({
    'roles': ['administrateur', 'direction', 'scolarite', 'finances'],
  });
  // Un enseignant et un étudiant de A seulement : A s'ouvre directement.
  for (final uid in ['prof', 'sara']) {
    await u.base.racine
        .doc('institutions/${u.b}/members/$uid')
        .delete()
        .catchError((_) {});
  }
  return u;
}

void main() {
  const formats = [
    ('320 px', Size(320, 568), 1.0, false, 'fr'),
    ('390 px arabe texte à 200 %', Size(390, 844), 2.0, true, 'ar'),
    ('390 px anglais texte à 200 %', Size(390, 844), 2.0, false, 'en'),
    ('paysage', Size(844, 390), 1.0, true, 'fr'),
    ('768 px arabe', Size(768, 1024), 1.0, false, 'ar'),
    ('1440 px', Size(1440, 900), 1.0, false, 'fr'),
  ];
  for (final (nom, taille, echelle, sombre, langue) in formats) {
    for (final uid in [null, 'pdg', 'directionA', 'prof', 'sara']) {
      testWidgets('$nom · ${uid ?? 'public'}', (tester) async {
        final u = await _donnees();
        final app =
            await _ouvrir(tester, u, uid, taille: taille, echelle: echelle);
        if (sombre) await app.container.read(themeProvider.notifier).toggle();
        if (langue != 'fr') {
          await app.container.read(localeProvider.notifier).setLocale(langue);
        }
        await app.stabiliser();
        for (final route in (await _routes(u))[uid]!) {
          final page = Uri.parse(route).path;
          if (app.chemin != page) await app.ouvrir(route);
          expect(app.chemin, page, reason: route);
          expect(tester.takeException(), isNull, reason: '$route ($nom)');
          expect(find.byType(CircularProgressIndicator), findsNothing,
              reason: 'chargement infini sur $route');
          for (final echec in ['Chargement impossible', 'Unable to load']) {
            expect(find.text(echec), findsNothing, reason: route);
          }
        }
      });
    }
  }

  testWidgets('chaque page montre les données du serveur', (tester) async {
    final u = await _donnees();
    final classe = '${AppRoutes.classesEtudiant}/${await u.premier('classes')}';
    for (final (uid, route, textes) in [
      (null, AppRoutes.offres, ['Pro']),
      ('pdg', AppRoutes.console, ['Clients actifs', 'Encaissé']),
      ('pdg', AppRoutes.consoleEtablissements, ['Université Fictive A']),
      ('pdg', '/platform/etablissements/${u.a}', ['UFA', 'Mauritanie']),
      ('pdg', AppRoutes.consoleFacturation, ['Université Fictive E']),
      ('directionA', AppRoutes.dashboardScolarite, ['Étudiants inscrits']),
      ('directionA', AppRoutes.etudiantsScolarite, ['Fictive']),
      ('directionA', AppRoutes.candidatures, ['ahmed']),
      ('directionA', AppRoutes.abonnement, ['F-2026-00001']),
      ('directionA', AppRoutes.statistiques, ['RSS L2']),
      ('prof', AppRoutes.classesEnseignant, ['Algo L2']),
      ('sara', AppRoutes.classesEtudiant, ['Algo L2']),
      ('sara', classe, ['Bonjour']),
      ('sara', AppRoutes.demarches, ['Algorithmique']),
      ('sara', '/etudiant/devoirs/qcm1/rendu', ['1 + 1', 'Pair ?']),
    ]) {
      final app = await _ouvrir(tester, u, uid, taille: const Size(800, 2400));
      if (app.chemin != route) await app.ouvrir(route);
      for (final x in textes) {
        expect(find.textContaining(x), findsWidgets, reason: '$x sur $route');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('gestes', () {
    testWidgets('A puis B : rien de A ne reste affiché dans B', (tester) async {
      final u = await Universites.charger();
      await u.base.racine.doc('institutions/${u.b}/classes/b1').set({
        'nom': 'Algo de B',
        'matiereId': 'algo',
        'promoId': 'RSS_L2',
        'enseignants': ['prof'],
        'enseignantsNoms': ['prof Test'],
        'archivee': false,
        'ouverte': true,
        'participants': 0,
      });
      final app = await _ouvrir(tester, u, 'prof');
      // Deux appartenances : l'application demande, elle ne devine pas.
      expect(app.chemin, AppRoutes.etablissements);
      await app.toucher(find.text('Espace enseignant').first);
      await app.ouvrir(AppRoutes.classesEnseignant);
      expect(find.text('Algo L2'), findsOneWidget);
      expect(find.text('Algo de B'), findsNothing);

      final contexte = app.container.read(contexteProvider.notifier);
      final change = contexte.ouvrir('prof', u.b, UserRole.enseignant);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await change;
      await app.stabiliser();
      expect(app.container.read(institutionIdProvider), u.b);
      await app.ouvrir(AppRoutes.classesEnseignant);
      expect(find.text('Algo L2'), findsNothing);
      expect(find.text('Algo de B'), findsOneWidget);
    });

    testWidgets('téléphone : le propriétaire peut quitter la console',
        (tester) async {
      final u = await _donnees();
      final app = await _ouvrir(tester, u, 'pdg');
      await app.ouvrir(AppRoutes.console);
      for (final nom in [
        'Mes établissements', 'Paramètres', 'Se déconnecter' //
      ]) {
        expect(find.byTooltip(nom), findsOneWidget, reason: nom);
      }
    });

    testWidgets('sans second facteur, la console ne montre rien',
        (tester) async {
      final u = await _donnees();
      final app = await AppTest.lancer(tester, uid: 'pdg', db: u.base);
      await app.ouvrir(AppRoutes.consoleEtablissements);
      expect(find.textContaining('Université Fictive'), findsNothing);
      expect(app.serveur.appels, isEmpty);
    });

    testWidgets('un lien de classe ouvre la demande, dans le bon établissement',
        (tester) async {
      final u = await _donnees();
      final app = await _ouvrir(tester, u, 'sara');
      await app.ouvrir(
          '${AppRoutes.classesEtudiant}?code=ABC2345&etablissement=${u.a}');
      await app.toucher(find.text('Rejoindre').last);
      final (action, donnees) = app.serveur.appels.last;
      expect(action, 'classe.rejoindre');
      expect(donnees['code'], 'ABC2345');
      expect(donnees['institutionId'], u.a);
      app.container
          .read(routerProvider)
          .go('${AppRoutes.classesEtudiant}?code=ABC2345&etablissement=${u.b}');
      await app.stabiliser();
      expect(find.textContaining('vient d\'un autre établissement'),
          findsOneWidget);
    });

    testWidgets('QCM : réponses envoyées une fois, sans réponse signalée',
        (tester) async {
      final u = await _donnees();
      await u.base.doc('rendus/qcm1_sara').delete();
      final app = await _ouvrir(tester, u, 'sara');
      app.serveur.repondre = (a, _) =>
          a == 'qcm.repondre' ? {'note': 10, 'bonnes': [], 'justes': 1} : null;
      await app.ouvrir('/etudiant/devoirs/qcm1/rendu');
      await app.toucher(find.text('2'));
      await app.toucher(find.text('Envoyer mes réponses'));
      expect(find.textContaining('1 question sans réponse.'), findsOneWidget);
      await app.toucher(find.text('Envoyer').last);
      final envois =
          app.serveur.appels.where((a) => a.$1 == 'qcm.repondre').toList();
      expect(envois.length, 1);
      expect(envois.single.$2['reponses'], [1, -1]);
      expect(find.text('Le corrigé sera visible après l\'échéance.'),
          findsOneWidget);
    });

    testWidgets('finances : ses pages seulement', (tester) async {
      final u = await _donnees();
      final app = await _ouvrir(tester, u, 'caisse');
      await app.ouvrir(AppRoutes.frais);
      expect(app.chemin, AppRoutes.frais);
      for (final page in [
        AppRoutes.publierResultats,
        AppRoutes.candidatures,
        AppRoutes.abonnement,
        AppRoutes.utilisateurs,
      ]) {
        await app.ouvrir(page);
        expect(app.chemin, AppRoutes.dashboardScolarite, reason: page);
      }
    });

    testWidgets('frais éteints : aucune trace pour l\'étudiant',
        (tester) async {
      final u = await _donnees();
      await u.base.racine
          .doc('institutions/${u.a}')
          .update({'fraisActifs': false});
      final app = await _ouvrir(tester, u, 'sara');
      await app.ouvrir(AppRoutes.demarches);
      expect(find.text('Frais'), findsNothing);
      expect(find.text('Reçus'), findsNothing);
    });
  });

  testWidgets('cibles tactiles et libellés accessibles', (tester) async {
    final semantique = tester.ensureSemantics();
    final u = await _donnees();
    for (final e in (await _routes(u)).entries) {
      final app = await _ouvrir(tester, u, e.key);
      for (final route in e.value) {
        if (app.chemin != Uri.parse(route).path) await app.ouvrir(route);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline),
            reason: route);
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline),
            reason: route);
      }
      await tester.pumpWidget(const SizedBox());
    }
    semantique.dispose();
  });
}
