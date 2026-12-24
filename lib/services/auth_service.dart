import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/l10n/langue.dart';
import 'backend.dart';
import 'publication_service.dart';
import 'refus_backend.dart';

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
  if (erreur is RefusBackend) return messageRefus(erreur);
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
      'invalid-verification-code' ||
      'invalid-multi-factor-session' =>
        t('Code incorrect ou expiré.'),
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

/// Identité d'une personne, commune à tous ses établissements.
class Identite {
  final String prenom, nom, email;
  const Identite(
      {required this.prenom, required this.nom, required this.email});
}

/// Clé à enregistrer dans une application d'authentification.
class PreparationTotp {
  final TotpSecret _secret;
  final String adresse;
  const PreparationTotp(this._secret, this.adresse);
  String get cle => _secret.secretKey;
}

class AuthService {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleSignIn Function() _google;

  AuthService(this._auth, this._db, {GoogleSignIn Function()? google})
      : _google = google ?? GoogleSignIn.new;

  static const _delai = Duration(seconds: 15);

  DocumentReference<Map<String, dynamic>> _identite(String uid) =>
      _db.collection('users').doc(uid);

  /// Identifiant du compte connecté, `null` après une déconnexion.
  Stream<String?> get uidStream =>
      _auth.authStateChanges().map((u) => u?.uid).distinct();

  Stream<Identite?> identiteStream(String uid) => _identite(uid)
      .snapshots()
      // Hors connexion, un document absent du cache peut exister.
      .where((d) => d.exists || !d.metadata.isFromCache)
      .map((d) => d.data() == null
          ? null
          : Identite(
              prenom: d.data()!['prenom']?.toString() ?? '',
              nom: d.data()!['nom']?.toString() ?? '',
              email: d.data()!['email']?.toString() ?? '',
            ));

  Future<void> _creerIdentite(User user, String prenom, String nom) =>
      _identite(user.uid).set({
        'prenom': prenom,
        'nom': nom,
        'email': user.email ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(_delai);

  /// Compte ouvert avant les établissements, ou inscription interrompue.
  Future<void> _assurerIdentite(User user) async {
    if ((await _identite(user.uid).get().timeout(_delai)).exists) return;
    final noms = (user.displayName ?? '').trim().split(' ');
    await _creerIdentite(
      user,
      noms.first.isEmpty
          ? (user.email ?? 'Compte').split('@').first
          : noms.first,
      noms.skip(1).join(' '),
    );
  }

  /// [demanderCode] reçoit l'indice du second facteur et rend le code saisi,
  /// ou `null` pour abandonner. Sans second facteur, il n'est pas appelé.
  Future<void> login(String email, String password,
      {Future<String?> Function(String indice)? demanderCode}) async {
    try {
      await _auth
          .signInWithEmailAndPassword(email: email, password: password)
          .timeout(_delai);
    } on FirebaseAuthMultiFactorException catch (e) {
      if (demanderCode == null) rethrow;
      await e.resolver
          .resolveSignIn(await _secondFacteur(e.resolver, demanderCode));
    }
    try {
      await _assurerIdentite(_auth.currentUser!);
    } catch (_) {
      // Sans identité, la session est inutilisable : on ne la laisse pas
      // ouverte.
      await _auth.signOut();
      rethrow;
    }
  }

  Future<MultiFactorAssertion> _secondFacteur(MultiFactorResolver resolver,
      Future<String?> Function(String indice) demanderCode) async {
    Future<String> code(String indice) async {
      final c = (await demanderCode(indice))?.trim();
      if (c == null || c.isEmpty) {
        throw AuthErreur(t('Connexion annulée.'));
      }
      return c;
    }

    final facteur = resolver.hints.first;
    if (facteur is! PhoneMultiFactorInfo) {
      return TotpMultiFactorGenerator.getAssertionForSignIn(
          facteur.uid, await code(facteur.displayName ?? ''));
    }
    final envoye = Completer<String>();
    await _auth.verifyPhoneNumber(
      multiFactorSession: resolver.session,
      multiFactorInfo: facteur,
      verificationCompleted: (_) {},
      verificationFailed: (e) {
        if (!envoye.isCompleted) envoye.completeError(e);
      },
      codeSent: (id, _) {
        if (!envoye.isCompleted) envoye.complete(id);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    final id = await envoye.future.timeout(const Duration(seconds: 60));
    return PhoneMultiFactorGenerator.getAssertion(PhoneAuthProvider.credential(
        verificationId: id, smsCode: await code(facteur.phoneNumber)));
  }

  /// Confirme l'identité avant une opération sensible.
  Future<void> reauthentifier(String password,
      {Future<String?> Function(String indice)? demanderCode}) async {
    final user = _auth.currentUser;
    if (user?.email == null) throw AuthErreur(t('Reconnectez-vous.'));
    try {
      await user!
          .reauthenticateWithCredential(EmailAuthProvider.credential(
              email: user.email!, password: password))
          .timeout(_delai);
    } on FirebaseAuthMultiFactorException catch (e) {
      if (demanderCode == null) rethrow;
      await e.resolver
          .resolveSignIn(await _secondFacteur(e.resolver, demanderCode));
    }
    await _auth.currentUser!.getIdToken(true);
  }

  /// La console du propriétaire n'accepte qu'une session à deux facteurs.
  Future<bool> aSecondFacteur() async {
    final user = _auth.currentUser;
    return user != null &&
        (await user.multiFactor.getEnrolledFactors()).isNotEmpty;
  }

  /// Vrai si cette session a été ouverte avec un second facteur.
  Future<bool> sessionDeuxFacteurs() async {
    final jeton = await _auth.currentUser?.getIdTokenResult().timeout(_delai);
    final firebase = jeton?.claims?['firebase'];
    return firebase is Map && firebase['sign_in_second_factor'] != null;
  }

  /// Prépare une application d'authentification (TOTP).
  Future<PreparationTotp> preparerSecondFacteur() async {
    final user = _auth.currentUser!;
    final secret = await TotpMultiFactorGenerator.generateSecret(
        await user.multiFactor.getSession());
    return PreparationTotp(
        secret,
        await secret.generateQrCodeUrl(
            accountName: user.email, issuer: 'UniTrack'));
  }

  Future<void> activerSecondFacteur(PreparationTotp p, String code) async {
    await _auth.currentUser!.multiFactor.enroll(
        await TotpMultiFactorGenerator.getAssertionForEnrollment(
            p._secret, code),
        displayName: 'Application');
    await _auth.currentUser!.getIdToken(true);
  }

  bool get emailVerifie => _auth.currentUser?.emailVerified ?? false;

  Future<void> envoyerVerification() =>
      _auth.currentUser!.sendEmailVerification().timeout(_delai);

  /// Faux si l'utilisateur ferme la fenêtre Google.
  Future<bool> signInWithGoogle() async {
    final compte = await _google().signIn();
    if (compte == null) return false;
    final jetons = await compte.authentication;
    final cred = await _auth.signInWithCredential(GoogleAuthProvider.credential(
      accessToken: jetons.accessToken,
      idToken: jetons.idToken,
    ));
    await _assurerIdentite(cred.user!);
    return true;
  }

  /// Crée une identité, sans aucun droit : ceux-ci viennent ensuite d'une
  /// invitation ou d'une demande acceptée par un établissement.
  Future<void> register({
    required String email,
    required String password,
    required String nom,
    required String prenom,
  }) async {
    final cred = await _auth
        .createUserWithEmailAndPassword(email: email, password: password)
        .timeout(_delai);
    try {
      await _creerIdentite(cred.user!, prenom, nom);
    } catch (_) {
      // Sans identité, l'adresse serait réservée par un compte inutilisable.
      await cred.user!.delete().catchError((_) {});
      await _auth.signOut();
      rethrow;
    }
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
