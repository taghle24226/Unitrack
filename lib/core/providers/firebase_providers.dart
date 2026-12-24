import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/backend.dart';

/// Points d'entrée Firebase, remplaçables dans les tests.
final firebaseAuthProvider = Provider((_) => FirebaseAuth.instance);
final firestoreProvider = Provider((_) => FirebaseFirestore.instance);
final storageProvider = Provider((_) => FirebaseStorage.instance);
final backendProvider = Provider<Backend>((ref) => BackendFirebase(
      () => FirebaseFunctions.instanceFor(region: BackendFirebase.region),
      ref.read(firestoreProvider).app.options.projectId,
    ));
