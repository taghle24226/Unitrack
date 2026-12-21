import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/router.dart';
import 'package:uni_track/models/user_model.dart';

AsyncValue<UserModel?> compte(UserRole role,
        {bool valide = true, String niveau = 'L2'}) =>
    AsyncData(UserModel(
      uid: 'u',
      email: '',
      nom: '',
      prenom: '',
      role: role,
      filiere: role == UserRole.etudiant && niveau.isNotEmpty ? 'RSS' : '',
      niveau: role == UserRole.etudiant ? niveau : '',
      createdAt: DateTime(2025),
      compteValide: valide,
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
  test('compte en attente et promotion manquante', () {
    expect(
        redirection(
            compte(UserRole.enseignant, valide: false), AppRoutes.creerCours),
        AppRoutes.compteEnAttente);
    expect(redirection(compte(UserRole.etudiant, niveau: ''), AppRoutes.notes),
        AppRoutes.completerProfil);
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
