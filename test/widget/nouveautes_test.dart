import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/affichage_provider.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/providers/rappels_provider.dart';
import 'package:uni_track/core/providers/settings_provider.dart';
import 'package:uni_track/features/auth/providers/session_provider.dart';
import 'package:uni_track/services/rappels_service.dart';

import '../aide.dart';

class _Systeme implements PlanificateurRappels {
  final actuels = <int, String>{};
  bool accepte = true;
  @override
  bool get disponible => true;
  @override
  Future<void> initialiser(void Function(String) ouvrir) async {}
  @override
  Future<bool> demanderAutorisation() async => accepte;
  @override
  Future<Map<int, String>> programmes() async => {...actuels};
  @override
  Future<void> programmer(Rappel r) async => actuels[r.id] = r.charge;
  @override
  Future<void> annuler(int id) async => actuels.remove(id);
}

void main() {
  // Mercredi, 7 h : la séance de 8 h 30 est à venir.
  final mercredi = DateTime.now().subtract(Duration(
      days: DateTime.now().weekday - 3,
      hours: DateTime.now().hour - 7,
      minutes: DateTime.now().minute));
  final horloge = horlogeProvider.overrideWithValue(() => mercredi);

  testWidgets('accueil étudiant : le prochain cours ouvre Aujourd\'hui',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'etu', overrides: [horloge]);
    expect(find.textContaining('Prochain cours'), findsOneWidget);
    expect(find.textContaining('Labo 1'), findsOneWidget);
    await app.toucher(find.textContaining('Prochain cours'));
    expect(app.chemin, AppRoutes.aujourdhui);
    expect(find.text('Séances'), findsOneWidget);
    expect(find.text('08:30'), findsOneWidget);
  });

  testWidgets('accueil enseignant : appel de la prochaine séance',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'prof', overrides: [horloge]);
    await app.toucher(find.text('Faire l\'appel'));
    expect(app.chemin, '/enseignant/absences/algo');
    await tester.binding.handlePopRoute();
    await app.stabiliser();
    await app.toucher(find.textContaining('Karim Cherif'));
    expect(app.chemin, '/enseignant/rendus/tp1_karim');
  });

  testWidgets('accueil scolarité : les comptes en attente sont filtrés',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'admin');
    await app.toucher(find.textContaining('Omar Lefevre'));
    expect(app.chemin, AppRoutes.utilisateurs);
    expect(find.textContaining('Omar Lefevre'), findsOneWidget);
    expect(find.text('Sara Benali'), findsNothing);
    await app.toucher(find.text('Voir tous les comptes'));
    expect(find.text('Sara Benali'), findsOneWidget);
  });

  testWidgets('un conflit est signalé, puis confirmé avant publication',
      (tester) async {
    final db = await baseDemo();
    await db.doc('edt/DSI_L1').set({
      ...(await db.doc('edt/RSS_L2').get()).data()!,
      'filiere': 'DSI',
      'niveau': 'L1',
    });
    final app = await AppTest.lancer(tester, uid: 'admin', db: db);
    expect(find.textContaining('demandée deux fois'), findsWidgets);
    await app.toucher(find.textContaining('demandée deux fois'));
    expect(app.chemin, AppRoutes.publierEdt);
    expect(find.textContaining('conflit'), findsWidgets);
    // Retirer une séance laisse quatre jours en conflit.
    await app.toucher(find.byIcon(Icons.delete_outline_rounded));
    await app.toucher(find.text('Publier l\'emploi du temps'));
    expect(find.text('Publier quand même'), findsOneWidget);
    final version = (await db.doc('edt/DSI_L1').get())['version'];
    await app.toucher(find.text('Annuler'));
    expect((await db.doc('edt/DSI_L1').get())['version'], version,
        reason: 'rien n\'est publié sans confirmation');
  });

  testWidgets('rappels : activés, annulés au rendu puis à la déconnexion',
      (tester) async {
    final systeme = _Systeme();
    final app = await AppTest.lancer(tester,
        uid: 'etu',
        overrides: [planificateurProvider.overrideWithValue(systeme)]);
    expect(systeme.actuels, isEmpty, reason: 'désactivés par défaut');

    await app.ouvrir(AppRoutes.settings);
    systeme.accepte = false;
    final bouton = find.text('Rappeler les échéances');
    await tester.scrollUntilVisible(bouton, 200,
        scrollable: find.byType(Scrollable).last);
    await app.toucher(bouton);
    expect(app.container.read(rappelsActifsProvider), isFalse);

    systeme.accepte = true;
    // Le message de refus recouvre l'interrupteur quelques secondes.
    await tester.pump(const Duration(seconds: 6));
    await app.stabiliser();
    await app.toucher(bouton);
    // Échéance dans moins de 24 h : il ne reste que le rappel des 2 h.
    expect(systeme.actuels, hasLength(1));

    await app.db.doc('rendus/tp1_etu').set({
      'devoirId': 'tp1',
      'etudiantId': 'etu',
      'statut': 'rendu',
      'rendusAt': dans(0),
    });
    await app.stabiliser();
    expect(systeme.actuels, isEmpty, reason: 'devoir rendu');

    await app.db.doc('rendus/tp1_etu').delete();
    await app.stabiliser();
    expect(systeme.actuels, hasLength(1));
    unawaited(app.container.read(authServiceProvider).logout());
    await app.stabiliser();
    expect(systeme.actuels, isEmpty, reason: 'déconnexion');
  });

  testWidgets('sans transparence ni animation, contraste élevé : aucun flou',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'etu');
    expect(find.byType(BackdropFilter), findsWidgets);
    final prefs = app.container.read(prefsAffichageProvider.notifier);
    await prefs.definir(sansTransparence: true, sansAnimations: true);
    await app.stabiliser();
    expect(find.byType(BackdropFilter), findsNothing);
    await prefs.definir(sansTransparence: false);
    await app.stabiliser();
    expect(find.byType(BackdropFilter), findsWidgets);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await app.stabiliser();
    expect(find.byType(BackdropFilter), findsNothing);
  });

  test('un appareil trop lent passe en surfaces opaques', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final mesure = c.read(appareilLentProvider.notifier);
    List<Duration> images(int lentes, int rapides) => [
          for (var i = 0; i < lentes; i++) const Duration(milliseconds: 40),
          for (var i = 0; i < rapides; i++) const Duration(milliseconds: 5),
        ];
    mesure.ajouter(images(20, 170));
    expect(c.read(appareilLentProvider), isFalse, reason: 'quelques à-coups');
    mesure.ajouter(images(90, 100));
    expect(c.read(appareilLentProvider), isTrue);
  });

  testWidgets('la navigation suit la largeur et reste complète',
      (tester) async {
    for (final (largeur, flottante) in [
      (390.0, true),
      (768.0, false),
      (1440.0, false)
    ]) {
      await AppTest.lancer(tester, uid: 'etu', taille: Size(largeur, 1800));
      if (flottante) {
        expect(find.text('Paramètres'), findsNothing);
      } else {
        for (final d in ['Emploi du temps', 'Bulletin', 'Paramètres']) {
          expect(
              find.bySemanticsLabel(RegExp(d)).evaluate().isNotEmpty ||
                  find.byTooltip(d).evaluate().isNotEmpty ||
                  find.text(d).evaluate().isNotEmpty,
              isTrue,
              reason: '$d à $largeur');
        }
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('changer de langue traduit l\'écran ouvert et inverse le sens',
      (tester) async {
    final app = await AppTest.lancer(tester, uid: 'etu');
    await app.ouvrir(AppRoutes.settings);
    await app.container.read(localeProvider.notifier).setLocale('ar');
    await app.stabiliser();
    expect(app.chemin, AppRoutes.settings);
    expect(find.text('الإعدادات'), findsWidgets);
    expect(Directionality.of(tester.element(find.text('الإعدادات').first)),
        TextDirection.rtl);
    await app.container.read(localeProvider.notifier).setLocale('en');
    await app.stabiliser();
    expect(find.text('Settings'), findsWidgets);
  });
}
