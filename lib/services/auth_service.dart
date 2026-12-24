import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/l10n/langue.dart';
import '../models/user_model.dart';
import 'publication_service.dart';

/// Erreur d'authentification formulée pour l'utilisateur.
class AuthErreur implements Exception {
  final String message;
  const AuthErreur(this.message);

  @override
  String toString() => message;
}

/// Traduit les erreurs techniques en messages compréhensibles.
String messageErreur(Object erreur) {
  if (erreur is AuthErreur) return erreur.message;
  if (erreur is PublicationRefusee) return _messagePublication(erreur);
  if (erreur is TimeoutException) {
    return t('Le serveur ne répond pas. Vérifiez votre connexion.');
  }
  if (erreur is FirebaseException) {
    return switch (erreur.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'INVALID_LOGIN_CREDENTIALS' =>
        t('Email ou mot de passe incorrect.'),
      'invalid-email' => t('Adresse email invalide.'),
      'email-already-in-use' => t('Un compte existe déjà avec cet email.'),
      'weak-password' => t('Mot de passe trop faible (6 caractères minimum).'),
      'user-disabled' => t('Ce compte a été désactivé.'),
      'too-many-requests' =>
        t('Trop de tentatives. Réessayez dans quelques minutes.'),
      'network-request-failed' ||
      'unavailable' ||
      'retry-limit-exceeded' =>
        t('Connexion impossible. Vérifiez votre réseau.'),
      'permission-denied' ||
      'unauthorized' =>
        t('Vous n\'avez pas l\'autorisation d\'effectuer cette action.'),
      'operation-not-allowed' => t('Ce mode de connexion n\'est pas activé.'),
      'object-not-found' => t('Ce fichier n\'existe plus.'),
      _ => t('Une erreur est survenue ({code}).', {'code': erreur.code}),
    };
  }
  return t('Une erreur inattendue est survenue.');
}

String _messagePublication(PublicationRefusee erreur) => switch (erreur) {
      MotifRequis() =>
        t('Des résultats sont déjà publiés. Indiquez un motif pour les rectifier.'),
      VersionDepassee(:final version) => t(
          'La version {n} vient d\'être publiée par un autre agent. Vérifiez le '
          'nouvel aperçu avant de continuer.',
          {'n': version}),
      PublicationInachevee(:final publication) => t(
          'Une publication commencée par {nom} n\'est pas terminée. Vérifiez '
          'qu\'elle n\'est plus en cours avant de la reprendre.',
          {'nom': publication.auteurNom}),
      PublicationReprise() =>
        t('Un autre agent a repris cette publication. Rien n\'a été publié ici.'),
      DepotIncomplet(:final recus, :final attendus) => t(
          'Seuls {recus} résultats sur {attendus} ont été reçus. Rien n\'est '
          'visible des étudiants : reprenez la publication.',
          {'recus': recus, 'attendus': attendus}),
    };

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleSignIn Function() _google;

  AuthService(this._auth, this._db, {GoogleSignIn Function()? google})
      : _google = google ?? GoogleSignIn.new;

  static const _delai = Duration(seconds: 15);

  DocumentReference<Map<String, dynamic>> _profil(String uid) =>
      _db.collection('utilisateurs').doc(uid);

  /// Identifiant du compte connecté, `null` après une déconnexion.
  Stream<String?> get uidStream =>
      _auth.authStateChanges().map((u) => u?.uid).distinct();

  /// Profil en temps réel. Émet `null` tant que le document n'existe pas, puis
  /// le profil dès sa création : l'inscription n'est donc plus interrompue.
  Stream<UserModel?> profilStream(String uid) => _profil(uid)
      .snapshots()
      // Hors connexion, un profil absent du cache n'est pas un profil absent.
      .where((d) => d.exists || !d.metadata.isFromCache)
      .map((d) => d.data() == null
          ? null
          : UserModel.fromMap({...d.data()!, 'uid': uid}));

  Future<UserModel?> getCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _profil(user.uid).get().timeout(_delai);
    return doc.data() == null
        ? null
        : UserModel.fromMap({...doc.data()!, 'uid': user.uid});
  }

  Future<UserModel> login(String email, String password) async {
    await _auth
        .signInWithEmailAndPassword(email: email, password: password)
        .timeout(_delai);
    try {
      final profil = await getCurrentUserModel();
      if (profil != null) return profil;
      throw AuthErreur(
          t('Ce compte n\'a pas de profil UniTrack. Contactez la scolarité.'));
    } catch (_) {
      // Sans profil, la session est inutilisable : on ne la laisse pas ouverte.
      await _auth.signOut();
      rethrow;
    }
  }

  /// `null` si l'utilisateur ferme la fenêtre Google.
  Future<UserModel?> signInWithGoogle() async {
    final compte = await _google().signIn();
    if (compte == null) return null;
    final jetons = await compte.authentication;
    final cred = await _auth.signInWithCredential(GoogleAuthProvider.credential(
      accessToken: jetons.accessToken,
      idToken: jetons.idToken,
    ));
    final existant = await getCurrentUserModel();
    if (existant != null) return existant;

    final noms = (cred.user!.displayName ?? 'Utilisateur').split(' ');
    final nouveau = UserModel(
      uid: cred.user!.uid,
      email: cred.user!.email ?? '',
      prenom: noms.first,
      nom: noms.skip(1).join(' '),
      role: UserRole.etudiant,
      filiere: '',
      niveau: '',
      createdAt: DateTime.now(),
    );
    await _profil(nouveau.uid).set(nouveau.toMap()).timeout(_delai);
    return nouveau;
  }

  Future<UserModel> register({
    required String email,
    required String password,
    required String nom,
    required String prenom,
    required UserRole role,
    required String filiere,
    required String niveau,
  }) async {
    final cred = await _auth
        .createUserWithEmailAndPassword(email: email, password: password)
        .timeout(_delai);
    final user = UserModel(
      uid: cred.user!.uid,
      email: email,
      nom: nom,
      prenom: prenom,
      role: role,
      filiere: filiere,
      niveau: niveau,
      createdAt: DateTime.now(),
      // Un compte enseignant ou scolarité donne accès aux données des autres :
      // il doit être validé par la scolarité.
      compteValide: role == UserRole.etudiant,
    );
    try {
      await _profil(user.uid).set(user.toMap()).timeout(_delai);
    } catch (_) {
      // Sans profil, l'adresse serait réservée par un compte inutilisable.
      await cred.user!.delete().catchError((_) {});
      await _auth.signOut();
      rethrow;
    }
    return user;
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email).timeout(_delai);

  Future<void> logout() async {
    await _auth.signOut();
    try {
      await _google().signOut();
    } catch (_) {
      // Google n'est pas configuré ou pas utilisé : la session Firebase, elle,
      // est bien fermée.
    }
  }
}
