import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/settings_provider.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/features/auth/providers/session_provider.dart';
import 'package:uni_track/models/user_model.dart';
import 'package:uni_track/services/backend.dart';

import '../aide.dart';

const _opp = AppRoutes.opportunites, _rec = AppRoutes.recrutement;

Future<AppTest> _ouvrir(WidgetTester tester, Reseau r, String uid,
    {Size taille = const Size(390, 844), double echelle = 1}) async {
  if (uid == 'pdg') {
    await r.base.racine.doc('plateforme/v1/equipe/pdg').set({
      'email': 'pdg@unitrack.test',
      'actif': true,
      'permissions': ['proprietaire'],
    });
  }
  final app = await AppTest.lancer(tester,
      auth: session(uid, secondFacteur: uid == 'pdg'),
      db: r.base,
      taille: taille,
      echelleTexte: echelle);
  app.serveur.repondre = (action, d) => r.repondre(uid, action, d);
  if (uid == 'reseaux') {
    // Membre de A et de C : l'établissement se choisit, il ne se devine pas.
    unawaited(app.container
        .read(contexteProvider.notifier)
        .ouvrir(uid, 'a', UserRole.enseignant));
    await app.stabiliser();
    app.container.read(routerProvider).go(AppRoutes.dashboardEnseignant);
    await app.stabiliser();
  }
  return app;
}

Map<String, List<String>> _routes(Reseau r) => {
      'reseaux': [
        AppRoutes.dashboardEnseignant,
        AppRoutes.notifications,
        _opp,
        for (final v in ['offres', 'candidatures', 'discussions', 'missions'])
          '$_opp?vue=$v',
        '$_opp/profil',
        '$_opp/cv',
        '$_opp/agenda',
        '$_opp/heures',
        for (final o in ['o1', 'o2', 'o3']) '$_opp/offres/${r.ids[o]}',
        '$_opp/fils/${r.ids['filId']}',
        '$_opp/fils/${r.ids['filPasse']}',
        '$_opp/missions/${r.ids['mission']}',
      ],
      'reseaux2': [_opp, '$_opp/fils/${r.ids['contact']}'],
      'agentB': [
        AppRoutes.dashboardScolarite,
        AppRoutes.notifications,
        _rec,
        for (final v in ['enseignants', 'offres', 'discussions', 'missions'])
          '$_rec?vue=$v',
        '$_rec/heures',
        for (final d in ['d1', 'd2']) '$_rec/enseignants/${r.ids[d]}',
        for (final o in ['o1', 'o2', 'o3']) '$_rec/offres/${r.ids[o]}',
        for (final f in ['filId', 'filPasse', 'contact'])
          '$_rec/fils/${r.ids[f]}',
        '$_rec/missions/${r.ids['mission']}',
      ],
      'adminB': [
        AppRoutes.parametres,
        _rec,
        '$_rec?affecter=${r.ids['filId']}',
        '$_rec/missions/${r.ids['mission']}',
      ],
      'pdg': [AppRoutes.consoleReseau],
    };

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
    for (final uid in ['reseaux', 'reseaux2', 'agentB', 'adminB', 'pdg']) {
      testWidgets('$nom · $uid', (tester) async {
        final r = await Reseau.charger();
        final app =
            await _ouvrir(tester, r, uid, taille: taille, echelle: echelle);
        if (sombre) await app.container.read(themeProvider.notifier).toggle();
        if (langue != 'fr') {
          await app.container.read(localeProvider.notifier).setLocale(langue);
        }
        await app.stabiliser();
        for (final route in _routes(r)[uid]!) {
          await app.ouvrir(route);
          expect(app.chemin, Uri.parse(route).path, reason: route);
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
    final r = await Reseau.charger();
    for (final (uid, route, textes) in [
      ('reseaux', _opp, ['Mardi', '14:00']),
      ('reseaux', '$_opp?vue=offres', ['Routage', 'Commutation']),
      ('reseaux', '$_opp?vue=candidatures', ['Routage']),
      ('reseaux', '$_opp?vue=discussions', ['Université Fictive B']),
      ('reseaux', '$_opp/cv', ['cv-nadia-fall.pdf']),
      ('reseaux', '$_opp/agenda', ['agenda']),
      ('reseaux', '$_opp/offres/${r.ids['o1']}', ['Routage', '2 h', 'Diplôme']),
      ('reseaux', '$_opp/fils/${r.ids['filId']}', ['16 h à 18 h', '16:00']),
      ('reseaux', AppRoutes.notifications, ['Nouvelle offre de vacation']),
      ('agentB', _rec, ['Vue d\'ensemble']),
      ('agentB', '$_rec?vue=enseignants', ['Nadia Fall', 'Cheikh Diop']),
      ('agentB', '$_rec?vue=offres', ['Routage', 'Sécurité des réseaux']),
      ('agentB', AppRoutes.dashboardScolarite, ['Nadia Fall']),
      ('agentB', '$_rec/offres/${r.ids['o1']}', ['Contact à votre initiative']),
      ('agentB', '$_rec/missions/${r.ids['mission']}', ['Nadia Fall']),
      ('pdg', AppRoutes.consoleReseau, ['Signalements', 'reste vide']),
    ]) {
      final app = await _ouvrir(tester, r, uid, taille: const Size(800, 2600));
      await app.ouvrir(route);
      for (final x in textes) {
        expect(find.textContaining(x), findsWidgets, reason: '$x sur $route');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('accessible en un geste depuis l\'accueil enseignant',
      (tester) async {
    final app = await _ouvrir(tester, await Reseau.charger(), 'reseaux');
    await app.toucher(find.text('Opportunités').first);
    expect(app.chemin, _opp);
  });

  testWidgets('la note interne n\'apparaît jamais côté enseignant',
      (tester) async {
    final r = await Reseau.charger();
    final app =
        await _ouvrir(tester, r, 'reseaux', taille: const Size(800, 2600));
    await app.ouvrir('$_opp/fils/${r.ids['filId']}');
    await app.toucher(find.byTooltip('Actions'));
    expect(find.text('Voir l\'offre'), findsOneWidget);
    expect(find.text('Compte rendu interne'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    final autre =
        await _ouvrir(tester, r, 'agentB', taille: const Size(800, 2600));
    await autre.ouvrir('$_rec/fils/${r.ids['filId']}');
    await autre.toucher(find.byTooltip('Actions'));
    await autre.toucher(find.text('Compte rendu interne'));
    expect(find.textContaining('Profil solide'), findsOneWidget);
  });

  // Le cache du téléphone n'est pas séparé par compte : sans réseau, les règles
  // ne protègent plus un document déjà lu. L'application doit donc refuser.
  testWidgets('même téléphone, autre compte : le cache ne montre rien',
      (tester) async {
    final r = await Reseau.charger();
    for (final (uid, chemin) in [
      ('muet', '$_opp/fils/${r.ids['filId']}'),
      ('muet', '$_opp/missions/${r.ids['mission']}'),
      ('agentB2', '$_rec/fils/${r.ids['filId']}'),
      ('agentC', '$_rec/fils/${r.ids['filId']}'),
      ('agentC', '$_rec/offres/${r.ids['o1']}'),
      ('agentC', '$_rec/missions/${r.ids['mission']}'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final app = await _ouvrir(tester, r, uid, taille: const Size(1000, 1800));
      await app.ouvrir(chemin);
      for (final prive in [
        'Nadia Fall',
        'Routage',
        'Université Fictive B · '
      ]) {
        expect(find.textContaining(prive), findsNothing,
            reason: '$uid sur $chemin : $prive');
      }
    }
  });

  testWidgets('module fermé : ni onglet, ni donnée, et comment l\'activer',
      (tester) async {
    final r = await Reseau.charger();
    await r.base.racine
        .doc('institutions/b')
        .update({'recrutement.actif': false});
    var app = await _ouvrir(tester, r, 'agentB');
    await app.ouvrir(_rec);
    expect(find.text('Le recrutement n\'est pas activé'), findsOneWidget);
    expect(find.text('Activer le recrutement'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    app = await _ouvrir(tester, r, 'adminB');
    await app.ouvrir(_rec);
    await app.toucher(find.text('Activer le recrutement'));
    expect(app.serveur.appels.last.$1, 'parametres.recrutement');
    expect(app.serveur.appels.last.$2['actif'], true);
  });

  testWidgets('sans permission, la page est refusée et absente du menu',
      (tester) async {
    final r = await Reseau.charger();
    for (final uid in ['sansDroit', 'eleve']) {
      final app = await _ouvrir(tester, r, uid, taille: const Size(1440, 900));
      expect(find.text('Recrutement'), findsNothing, reason: uid);
      await app.ouvrir(_rec);
      expect(app.chemin, isNot(_rec), reason: uid);
      await app.ouvrir(_opp);
      expect(app.chemin, isNot(_opp), reason: uid);
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('alertes', () {
    testWidgets('reçue dans B, ouverte depuis un autre établissement',
        (tester) async {
      final r = await Reseau.charger();
      // L'agent de B travaille aussi dans C, ouvert à cet instant.
      final ref = r.base.racine.doc('institutions/b/members/agentB');
      await r.base.racine
          .doc('institutions/c/members/agentB')
          .set((await ref.get()).data()!);
      final app = await _ouvrir(tester, r, 'agentB');
      unawaited(app.container
          .read(contexteProvider.notifier)
          .ouvrir('agentB', 'c', UserRole.scolarite));
      await app.stabiliser();
      await app.ouvrir(AppRoutes.notifications);
      await app.toucher(find.text('Nouvelle candidature').first);
      await app.stabiliser();
      final u = app.container.read(currentUserProvider).requireValue!;
      expect(u.institutionId, 'b');
      expect(app.chemin, startsWith('$_rec/fils/'));
      expect(app.serveur.appels.map((a) => a.$1), contains('reseau.lu'));
    });

    testWidgets('une alerte périmée le dit', (tester) async {
      final r = await Reseau.charger();
      final app =
          await _ouvrir(tester, r, 'reseaux', taille: const Size(390, 3000));
      await app.ouvrir(AppRoutes.notifications);
      expect(find.textContaining('plus d\'actualité'), findsWidgets);
    });
  });

  group('gestes', () {
    testWidgets('candidature : message et offre visée, une seule fois',
        (tester) async {
      final r = await Reseau.charger();
      final app =
          await _ouvrir(tester, r, 'reseaux', taille: const Size(800, 1800));
      await app.ouvrir('$_opp/offres/${r.ids['o2']}');
      await app.toucher(find.text('Proposer ma candidature'));
      await app.saisir('Message', 'Je peux assurer ce remplacement.');
      await app.toucher(find.text('Envoyer ma candidature'));
      final envois = app.serveur.appels.where((a) => a.$1 == 'reseau.repondre');
      expect(envois, hasLength(1));
      expect(envois.single.$2['offreId'], r.ids['o2']);
      expect(envois.single.$2['genre'], 'candidature');
      expect('${envois.single.$2['cle']}', isNotEmpty);
    });

    testWidgets('confirmation : l\'enseignante accepte 16-18', (tester) async {
      final r = await Reseau.charger();
      final app =
          await _ouvrir(tester, r, 'reseaux', taille: const Size(800, 2600));
      await app.ouvrir('$_opp/fils/${r.ids['filId']}');
      await app.toucher(find.text('Accepter').first);
      await app.toucher(find.text('Confirmer la mission').last);
      final (action, d) = app.serveur.appels
          .lastWhere((a) => a.$1 == 'fil.confirmer', orElse: () => ('', {}));
      expect(action, 'fil.confirmer');
      expect(d['propositionId'], r.ids['p1']);
      expect(d['accepter'], true);
    });

    testWidgets('message non envoyé : gardé, avec sa raison et un renvoi',
        (tester) async {
      final r = await Reseau.charger();
      final app =
          await _ouvrir(tester, r, 'agentB', taille: const Size(800, 1400));
      await app.ouvrir('$_rec/fils/${r.ids['filId']}');
      app.serveur.repondre = (action, d) => action == 'fil.envoyer'
          ? throw const RefusBackend('fil-ferme', 'x')
          : r.repondre('agentB', action, d);
      await tester.enterText(find.byType(TextField).last, 'Bonjour encore');
      await tester.pump();
      await app.toucher(find.byTooltip('Envoyer'));
      expect(find.text('Bonjour encore'), findsOneWidget);
      expect(find.textContaining('Cette discussion est fermée.'), findsWidgets);
      final premier =
          app.serveur.appels.lastWhere((a) => a.$1 == 'fil.envoyer').$2['cle'];
      app.serveur.repondre = (a, d) => r.repondre('agentB', a, d);
      await app.toucher(find.text('Réessayer').first);
      // Même clé : un message déjà reçu ne serait pas doublé.
      expect(
          app.serveur.appels.lastWhere((a) => a.$1 == 'fil.envoyer').$2['cle'],
          premier);
    });
  });

  testWidgets('aide : rien de technique ne part sans accord', (tester) async {
    final r = await Reseau.charger();
    RefusBackend.derniere = 'UT-ABCDEFGH';
    addTearDown(() => RefusBackend.derniere = '');
    final app =
        await _ouvrir(tester, r, 'reseaux', taille: const Size(800, 1800));
    await app.ouvrir(AppRoutes.settings);
    await app.toucher(find.text('Signaler un problème'));
    expect(find.text('UT-ABCDEFGH'), findsOneWidget);
    expect(find.text('Informations jointes'), findsNothing);
    await app.toucher(find.text('Où est le problème ?').last);
    await app.toucher(find.text('Autre').last);
    await app.saisir('Que s\'est-il passé ?', 'La page reste vide.');
    await app.toucher(find.text('Envoyer').last);
    var d = app.serveur.appels.lastWhere((a) => a.$1 == 'aide.demander').$2;
    expect(d['consentement'], false);
    expect(d.keys, isNot(contains('ecran')));

    await app.toucher(find.text('Signaler un problème'));
    await app.toucher(find.text('Où est le problème ?').last);
    await app.toucher(find.text('Autre').last);
    await app.saisir('Que s\'est-il passé ?', 'Encore.');
    await app.toucher(find.text('Joindre les informations techniques'));
    expect(find.text('Informations jointes'), findsOneWidget);
    await app.toucher(find.text('Envoyer').last);
    d = app.serveur.appels.lastWhere((a) => a.$1 == 'aide.demander').$2;
    expect(d['ecran'], AppRoutes.settings);
  });
}
