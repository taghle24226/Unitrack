import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/firebase_providers.dart';
import '../../../models/user_model.dart';
import '../../../services/auth_service.dart';

final authServiceProvider = Provider(
  (ref) => AuthService(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

final _uidProvider =
    StreamProvider<String?>((ref) => ref.watch(authServiceProvider).uidStream);

/// Profil du compte connecté, `null` hors session.
final currentUserProvider = StreamProvider<UserModel?>((ref) async* {
  final uid = await ref.watch(_uidProvider.future);
  if (uid == null) {
    yield null;
  } else {
    yield* ref.watch(authServiceProvider).profilStream(uid);
  }
});
