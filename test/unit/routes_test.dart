import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/models/user_model.dart';

AsyncValue<UserModel?> compte(UserRole role,
        {String institution = 'uni-a',
        String niveau = 'L2',
        Set<String> droits = const {},
        Set<String> plateforme = const {}}) =>
    AsyncData(UserModel(
      uid: 'u',
      email: '',
      nom: '',
      prenom: '',
      role: role,
      filiere: role == UserRole.etudiant && niveau.isNotEmpty ? 'RSS' : '',
      niveau: role == UserRole.etudiant ? niveau : '',
      createdAt: DateTime(2025),
      institutionId: institution,
      roles: {role.name},
      droits: droits,
      plateforme: plateforme,
    ));

void main() {
  test('chaque rôle reste dans son espace', () {
    for (final role in UserRole.values) {
      final session = compte(role);
      expect(redirection(session, AppRoutes.login), accueilDe(role));
      expect(redirection(session, accueilDe(role)), isNull);
      expect(redirection(session, AppRoutes.settings), isNull);
      for (final autre in UserRole.values.where((r) => r != role)) {
        expect(redirection(session, accueilDe(autre)), accueilDe(role));
      }
    }
  });
  test('sans session : connexion', () {
    const vide = AsyncData<UserModel?>(null);
    expect(redirection(vide, AppRoutes.notes), AppRoutes.login);
    expect(redirection(vide, AppRoutes.register), isNull);
    expect(redirection(vide, AppRoutes.forgotPassword), isNull);
  });
  test('sans établissement ouvert : la liste, et aucune donnée', () {
    for (final role in UserRole.values) {
      final session = compte(role, institution: '');
      for (final page in [AppRoutes.notes, accueilDe(role), AppRoutes.login]) {
        expect(redirection(session, page), AppRoutes.etablissements);
      }
      expect(redirection(session, AppRoutes.etablissements), isNull);
      expect(redirection(session, AppRoutes.rejoindre), isNull);
    }
  });
  test('étudiant sans promotion', () {
    expect(redirection(compte(UserRole.etudiant, niveau: ''), AppRoutes.notes),
        AppRoutes.sansPromotion);
  });
  test('la console est réservée à l\'équipe de la plateforme', () {
    final directeur = compte(UserRole.scolarite,
        droits: {for (final d in droitsPages.values) ...d});
    for (final page in [
      AppRoutes.console,
      AppRoutes.consoleFacturation,
      '/platform/etablissements/uni-b'
    ]) {
      expect(redirection(directeur, page), AppRoutes.dashboardScolarite);
      expect(redirection(const AsyncData(null), page), AppRoutes.login);
      expect(
          redirection(
              compte(UserRole.etudiant,
                  institution: '', plateforme: {'proprietaire'}),
              page),
          isNull);
    }
    // Le propriétaire n'entre pas pour autant dans un établissement.
    expect(
        redirection(
            compte(UserRole.scolarite,
                institution: '', plateforme: {'proprietaire'}),
            AppRoutes.dashboardScolarite),
        AppRoutes.console);
  });
  test('chaque page d\'administration exige son droit', () {
    droitsPages.forEach((page, droits) {
      expect(redirection(compte(UserRole.scolarite), page),
          AppRoutes.dashboardScolarite,
          reason: page);
      for (final d in droits) {
        expect(
            redirection(compte(UserRole.scolarite, droits: {d}), page), isNull,
            reason: '$page avec $d');
      }
    });
  });
  test('les pages publiques s\'ouvrent avec ou sans compte', () {
    for (final page in [
      AppRoutes.offres,
      AppRoutes.verifier,
      AppRoutes.candidature,
      '/invitation/abc'
    ]) {
      expect(redirection(const AsyncData(null), page), isNull);
      expect(redirection(compte(UserRole.etudiant), page), isNull);
    }
  });
  test('une invitation survit à la connexion et à l\'inscription', () {
    final session = compte(UserRole.etudiant, institution: '');
    for (final page in [AppRoutes.login, AppRoutes.register]) {
      expect(redirection(session, page, suite: '/invitation/abc'),
          '/invitation/abc');
    }
    final lien = redirection(const AsyncData(null), AppRoutes.rejoindre,
        adresse: '/rejoindre?code=DUNES234')!;
    expect(Uri.parse(lien).path, AppRoutes.login);
    expect(
        redirection(session, AppRoutes.login,
            suite: Uri.parse(lien).queryParameters['suite']),
        '/rejoindre?code=DUNES234');
  });
  test('pendant le chargement : écran de démarrage, sans oublier la page', () {
    const chargement = AsyncLoading<UserModel?>();
    final attente = redirection(chargement, AppRoutes.notes)!;
    expect(Uri.parse(attente).path, AppRoutes.splash);
    expect(Uri.parse(attente).queryParameters['suite'], AppRoutes.notes);
    expect(redirection(chargement, AppRoutes.login), isNull);
    expect(redirection(chargement, AppRoutes.splash), isNull);
  });
  test('après le démarrage : retour à la page demandée si elle est permise',
      () {
    final etudiant = compte(UserRole.etudiant);
    expect(redirection(etudiant, AppRoutes.splash, suite: AppRoutes.notes),
        AppRoutes.notes);
    // Page d'un autre rôle : accueil du rôle, comme une navigation normale.
    expect(redirection(etudiant, AppRoutes.splash, suite: AppRoutes.creerCours),
        accueilDe(UserRole.etudiant));
    // Adresse externe ignorée.
    expect(redirection(etudiant, AppRoutes.splash, suite: '//exemple.com'),
        accueilDe(UserRole.etudiant));
    expect(
        redirection(const AsyncData(null), AppRoutes.splash,
            suite: AppRoutes.notes),
        AppRoutes.login);
  });
}
