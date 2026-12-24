import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Options de compilation (`--dart-define`).
abstract final class AppConfig {
  /// Branche l'application sur les émulateurs Firebase locaux.
  /// Ignoré en Release : une version publiée ne peut pas viser un émulateur.
  static const _emulateurs = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static bool get emulateurs => _emulateurs && !kReleaseMode;

  /// Adresse publique de l'application, pour les liens envoyés par message.
  /// Sur le web, celle du site ouvert.
  static const _adresse = String.fromEnvironment('ADRESSE_PUBLIQUE');
  static String get adressePublique => _adresse.isNotEmpty
      ? _adresse
      : kIsWeb
          ? Uri.base.origin
          : '';

  /// La connexion Google exige des identifiants OAuth absents de la
  /// configuration Firebase actuelle : le bouton reste masqué sans eux.
  static const connexionGoogle = bool.fromEnvironment('GOOGLE_SIGN_IN');

  /// Configuration Firebase de la plateforme, `null` si le web n'est pas encore
  /// enregistré dans le projet Firebase (voir docs/WEB_SETUP.md).
  static FirebaseOptions? get optionsFirebase {
    try {
      return DefaultFirebaseOptions.currentPlatform;
    } on UnsupportedError {
      if (!kIsWeb) rethrow;
    }
    const appId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
    const cle = String.fromEnvironment('FIREBASE_WEB_API_KEY');
    if (appId.isNotEmpty && cle.isNotEmpty) {
      return const FirebaseOptions(
        apiKey: cle,
        appId: appId,
        messagingSenderId: '720225884111',
        projectId: 'unitrack-2026',
        authDomain: 'unitrack-2026.firebaseapp.com',
        storageBucket: 'unitrack-2026.firebasestorage.app',
      );
    }
    // Les émulateurs locaux ne vérifient pas ces identifiants.
    if (emulateurs) {
      return const FirebaseOptions(
        apiKey: 'cle-emulateurs',
        appId: '1:720225884111:web:emulateurs',
        messagingSenderId: '720225884111',
        projectId: 'unitrack-2026',
        storageBucket: 'unitrack-2026.firebasestorage.app',
      );
    }
    return null;
  }

  /// Depuis l'émulateur Android, la machine hôte répond sur 10.0.2.2.
  static String get hoteEmulateurs =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? '10.0.2.2'
          : '127.0.0.1';

  static Future<void> brancherEmulateurs() async {
    final hote = hoteEmulateurs;
    await FirebaseAuth.instance.useAuthEmulator(hote, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(hote, 8080);
    await FirebaseStorage.instance.useStorageEmulator(hote, 9199);
    FirebaseFunctions.instanceFor(region: 'europe-west1')
        .useFunctionsEmulator(hote, 5001);
  }
}
