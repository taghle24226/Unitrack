import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/promo.dart';
import '../../services/unitrack_repository.dart';
import 'firebase_providers.dart';

/// Établissement ouvert et périmètre de lecture du membre. En texte, pour que
/// les flux ne repartent que si l'une de ces valeurs change vraiment.
final _perimetreProvider = Provider<(String, String, String)>((ref) {
  final u = ref.watch(currentUserProvider).valueOrNull;
  return (
    u?.institutionId ?? '',
    (u?.cibles ?? const []).join('\n'),
    (u?.campus ?? const []).join('\n'),
  );
});

/// Identifiant de l'établissement ouvert, vide sinon.
final institutionIdProvider =
    Provider<String>((ref) => ref.watch(_perimetreProvider).$1);

List<String> _lignes(String s) => s.isEmpty ? const [] : s.split('\n');

final repositoryProvider = Provider((ref) {
  final (institution, cibles, campus) = ref.watch(_perimetreProvider);
  return UniTrackRepository(
    ref.watch(firestoreProvider),
    () => ref.read(storageProvider),
    institutionId: institution,
    cibles: _lignes(cibles),
    campus: _lignes(campus),
  );
});

/// Tous les flux dépendent du compte connecté : ils sont fermés et vidés au
/// changement de compte, et n'écoutent que tant qu'un écran les utilise.
///
/// `null` aussi tant qu'aucun établissement n'est ouvert.
String? uidOuvert(Ref ref) => ref.watch(currentUserProvider.select((u) =>
    (u.valueOrNull?.institutionId ?? '').isEmpty ? null : u.valueOrNull!.uid));

final promoProvider = Provider<Promo?>((ref) =>
    ref.watch(currentUserProvider.select((u) => Promo.de(u.valueOrNull))));

AutoDisposeStreamProvider<List<T>> parUid<T>(
  Stream<List<T>> Function(UniTrackRepository repo, String uid) lire,
) =>
    StreamProvider.autoDispose((ref) {
      final uid = uidOuvert(ref);
      return uid == null
          ? Stream.value(const [])
          : lire(ref.watch(repositoryProvider), uid);
    });

AutoDisposeStreamProvider<List<T>> parPromo<T>(
  Stream<List<T>> Function(UniTrackRepository repo, Promo promo) lire,
) =>
    StreamProvider.autoDispose((ref) {
      final promo = ref.watch(promoProvider);
      return promo == null
          ? Stream.value(const [])
          : lire(ref.watch(repositoryProvider), promo);
    });

/// Combine plusieurs flux : erreur si l'un échoue, chargement si l'un attend.
AsyncValue<T> combiner<T>(
    List<AsyncValue<Object?>> sources, T Function() calcul) {
  for (final s in sources) {
    if (s.hasError && !s.hasValue) return AsyncError(s.error!, s.stackTrace!);
  }
  if (sources.any((s) => !s.hasValue)) return const AsyncLoading();
  return AsyncData(calcul());
}

/// Remplacée dans les tests pour figer la date.
final horlogeProvider = Provider<DateTime Function()>((_) => DateTime.now);
