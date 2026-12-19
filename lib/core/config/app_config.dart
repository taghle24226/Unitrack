import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Options de compilation (`--dart-define`).
abstract final class AppConfig {
  /// Branche l'application sur les émulateurs Firebase locaux.
  /// Ignoré en Release : une version publiée ne peut pas viser un émulateur.
  static const _emulateurs = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static bool get emulateurs => _emulateurs && !kReleaseMode;

  /// La connexion Google exige des identifiants OAuth absents de la
  /// configuration Firebase actuelle : le bouton reste masqué sans eux.
  static const connexionGoogle = bool.fromEnvironment('GOOGLE_SIGN_IN');

  static Future<void> brancherEmulateurs() async {
    // Depuis l'émulateur Android, la machine hôte répond sur 10.0.2.2.
    final hote = defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    await FirebaseAuth.instance.useAuthEmulator(hote, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(hote, 8080);
    await FirebaseStorage.instance.useStorageEmulator(hote, 9199);
  }
}
