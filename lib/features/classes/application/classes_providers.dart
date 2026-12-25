import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/listes/fil_pagine.dart';
import '../../../core/providers/contexte_provider.dart';
import '../../../models/cours_model.dart';
import '../../../models/devoir_model.dart';
import '../../../models/fiche.dart';
import '../../../models/rendu_model.dart';
import '../../../models/user_model.dart';
import '../../../services/unitrack_repository.dart';
import '../../auth/providers/session_provider.dart';

final mesDevoirsProvider = StreamProvider.autoDispose<List<DevoirModel>>(
    (ref) => ref.watch(promoProvider) == null
        ? Stream.value(const [])
        : ref.watch(repositoryProvider).mesDevoirs());

final mesRendusProvider = parUid<RenduModel>((r, u) => r.rendusEtudiant(u));

final coursPubliesProvider = StreamProvider.autoDispose
    .family<List<CoursModel>, String>((ref, matiereId) =>
        ref.watch(repositoryProvider).coursPublies(matiereId));

final rendusEnseignantProvider =
    parUid<RenduModel>((r, u) => r.rendusEnseignant(u));

final devoirsEnseignantProvider =
    parUid<DevoirModel>((r, u) => r.devoirsEnseignant(u));

/// Échéance de chaque devoir de l'enseignant.
final echeancesProvider = Provider.autoDispose<Map<String, DateTime>>((ref) => {
      for (final d in ref.watch(devoirsEnseignantProvider).valueOrNull ??
          const <DevoirModel>[])
        d.id: d.deadline,
    });

final coursEnseignantProvider =
    parUid<CoursModel>((r, u) => r.coursEnseignant(u));

/// Une classe. Un étudiant ne peut lire que celles qu'il a rejointes.
final classeProvider = StreamProvider.autoDispose.family<Fiche?, String>(
    (ref, id) => uidOuvert(ref) == null
        ? Stream.value(null)
        : ref.watch(repositoryProvider).dossier('classes/$id'));

/// Classes que la personne enseigne ou suit. La scolarité parcourt toutes
/// celles de l'établissement avec une liste paginée.
final classesProvider = Provider.autoDispose<AsyncValue<List<Fiche>>>((ref) {
  final u = ref.watch(currentUserProvider).valueOrNull;
  if (u == null) return const AsyncData([]);
  if (u.role != UserRole.etudiant) return ref.watch(_classesProvider);
  final lues = [for (final id in u.classes) ref.watch(classeProvider(id))];
  return combiner(
      lues,
      () => [
            for (final c in lues)
              if (c.value != null) c.value!,
          ]);
});

final _classesProvider = parUid<Fiche>((r, uid) => r.classesDe(uid));

final participantsProvider = StreamProvider.autoDispose
    .family<List<Fiche>, String>(
        (ref, id) => ref.watch(repositoryProvider).participants(id));

/// Supports d'une classe, avec les brouillons de l'enseignant connecté.
final coursClasseProvider = Provider.autoDispose
    .family<AsyncValue<List<CoursModel>>, String>((ref, id) {
  final publies = ref.watch(_coursClasseProvider(id));
  final prof = ref.watch(currentUserProvider
      .select((u) => u.valueOrNull?.role == UserRole.enseignant));
  final miens = prof
      ? ref.watch(coursEnseignantProvider)
      : const AsyncData(<CoursModel>[]);
  return combiner(
      [publies, miens],
      () => [
            for (final c in miens.requireValue)
              if (c.classeId == id && c.statut == StatutCours.brouillon) c,
            ...publies.requireValue,
          ]);
});

final _coursClasseProvider = StreamProvider.autoDispose
    .family<List<CoursModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).coursClasse(id));

final devoirsClasseProvider = StreamProvider.autoDispose
    .family<List<DevoirModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).devoirsClasse(id));

/// Fil d'une classe. Un étudiant ne lit que les annonces dont l'heure est
/// venue ; la liste est relue chaque minute pour celles qui sont programmées.
final annoncesProvider =
    StreamProvider.autoDispose.family<List<Fiche>, String>((ref, id) {
  final depot = ref.watch(repositoryProvider);
  final etudiant = ref.watch(currentUserProvider
      .select((u) => u.valueOrNull?.role == UserRole.etudiant));
  if (!etudiant) return depot.annonces(id);
  final relire = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(relire.cancel);
  return _annoncesPubliees(depot, id, ref.watch(horlogeProvider)());
});

/// Une horloge en avance demanderait des annonces à venir, que les règles
/// refusent en bloc : la lecture reprend alors dix minutes plus tôt.
Stream<List<Fiche>> _annoncesPubliees(
    UniTrackRepository depot, String id, DateTime maintenant) async* {
  try {
    await for (final l in depot.annonces(id, jusqua: maintenant)) {
      yield l;
    }
  } on FirebaseException catch (e) {
    if (e.code != 'permission-denied') rethrow;
    yield* depot.annonces(id,
        jusqua: maintenant.subtract(const Duration(minutes: 10)));
  }
}

typedef FilAnnonce = ({String classe, String annonce});

/// Commentaires d'une annonce, lus par la fin.
final filCommentairesProvider =
    Provider.autoDispose.family<FilPagine, FilAnnonce>((ref, a) {
  final prof = ref.watch(currentUserProvider
      .select((u) => u.valueOrNull?.role == UserRole.enseignant));
  final fil = ref
      .watch(repositoryProvider)
      .commentaires(a.classe, a.annonce, moderation: prof);
  ref.onDispose(fil.fermer);
  return fil;
});

final commentairesProvider = StreamProvider.autoDispose
    .family<EtatFil, FilAnnonce>(
        (ref, a) => ref.watch(filCommentairesProvider(a)).etats);

final favorisProvider = StreamProvider.autoDispose<Set<String>>((ref) {
  final uid = uidOuvert(ref);
  return uid == null
      ? Stream.value(const {})
      : ref.watch(repositoryProvider).favoris(uid);
});

final versionsRenduProvider = StreamProvider.autoDispose
    .family<List<Fiche>, String>(
        (ref, id) => ref.watch(repositoryProvider).versionsRendu(id));
