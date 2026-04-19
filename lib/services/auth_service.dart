import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  final _googleSignIn = GoogleSignIn();

  // Stream en temps réel de l'état auth + profil Firestore
  Stream<UserModel?> get userStream => _auth.authStateChanges().asyncMap(
        (firebaseUser) async {
          if (firebaseUser == null) return null;
          final doc =
              await _db.collection('utilisateurs').doc(firebaseUser.uid).get();
          if (!doc.exists) return null;
          return UserModel.fromMap(doc.data()!);
        },
      );

  // Lecture ponctuelle sans appel réseau si déjà connecté
  Future<UserModel?> getCurrentUserModel() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _db.collection('utilisateurs').doc(user.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromMap(doc.data()!);
  }

  Future<UserModel?> login(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
    return getCurrentUserModel();
  }

  Future<UserModel?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCred = await _auth.signInWithCredential(credential);
    final uid = userCred.user!.uid;

    final doc = await _db.collection('utilisateurs').doc(uid).get();
    if (doc.exists) return UserModel.fromMap(doc.data()!);

    final nameParts =
        (userCred.user!.displayName ?? 'Utilisateur').split(' ');
    final prenom = nameParts.first;
    final nom =
        nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

    final newUser = UserModel(
      uid: uid,
      email: userCred.user!.email ?? '',
      nom: nom,
      prenom: prenom,
      role: UserRole.etudiant,
      filiere: '',
      niveau: '',
      createdAt: DateTime.now(),
    );
    await _db.collection('utilisateurs').doc(uid).set(newUser.toMap());
    return newUser;
  }

  Future<UserModel?> register({
    required String email,
    required String password,
    required String nom,
    required String prenom,
    required UserRole role,
    required String filiere,
    required String niveau,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = UserModel(
      uid: cred.user!.uid,
      email: email,
      nom: nom,
      prenom: prenom,
      role: role,
      filiere: filiere,
      niveau: niveau,
      createdAt: DateTime.now(),
    );
    await _db.collection('utilisateurs').doc(cred.user!.uid).set(user.toMap());
    return user;
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> logout() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }
}
