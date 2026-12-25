import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/providers/contexte_provider.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/matiere_model.dart';
import '../../../models/module_model.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

/// Fiche de l'établissement ouvert, `null` si aucun ne l'est.
final etablissementProvider = StreamProvider<Etablissement?>((ref) {
  final id = ref.watch(institutionIdProvider);
  return id.isEmpty
      ? Stream.value(null)
      : ref.watch(firestoreProvider).doc('institutions/$id').snapshots().map(
          (d) =>
              d.data() == null ? null : Etablissement.fromMap(d.data()!, id));
});

/// Calendrier de l'établissement : fuseau, jours ouvrés, semestres, fériés.
final calendrierProvider = Provider<CalendrierUniversitaire>((ref) =>
    ref.watch(etablissementProvider.select((e) => e.valueOrNull?.calendrier)) ??
    const CalendrierUniversitaire());

/// Fuseau dans lequel les heures s'affichent. Suivi par l'application entière.
final fuseauProvider = Provider<tz.Location?>((ref) => fuseauAffiche =
    ref.watch(institutionIdProvider).isEmpty
        ? null
        : ref.watch(calendrierProvider).lieu);

/// Formations de l'établissement, fermées comprises.
final filieresProvider = parUid<Filiere>((r, _) => r.filieres());

final structuresProvider = parUid<Structure>((r, _) => r.structures());

/// Promotions ouvertes. Chaque établissement a son propre catalogue.
final promosProvider = Provider.autoDispose<AsyncValue<List<Promo>>>(
    (ref) => ref.watch(filieresProvider).whenData((l) => [
          for (final f in l)
            if (f.active) ...f.promos,
        ]));

final mesMatieresProvider = parPromo<MatiereModel>((r, p) => r.matieresDe(p));

/// Date et heure à l'horloge de l'établissement.
final maintenantLocalProvider = Provider<DateTime Function()>((ref) {
  final horloge = ref.watch(horlogeProvider);
  final calendrier = ref.watch(calendrierProvider);
  return () => calendrier.aHeureLocale(horloge());
});

final anneeEnCoursProvider = Provider<String>((ref) => ref
    .watch(calendrierProvider)
    .anneeUniversitaire(ref.watch(maintenantLocalProvider)()));

/// Codes des semestres de l'établissement, dans l'ordre.
final codesSemestresProvider = Provider<List<String>>(
    (ref) => [for (final s in ref.watch(calendrierProvider).semestres) s.code]);

final semestreCalendrierProvider = Provider<String>((ref) => ref
    .watch(calendrierProvider)
    .semestre(ref.watch(maintenantLocalProvider)())
    .code);

final matieresEnseignantProvider =
    parUid<MatiereModel>((r, u) => r.matieresEnseignant(u));

final etudiantsPromoProvider = StreamProvider.autoDispose
    .family<List<UserModel>, Promo>((ref, promo) => uidOuvert(ref) == null
        ? Stream.value(const [])
        : ref.watch(repositoryProvider).etudiantsDe(promo));

final personnelProvider = parUid<UserModel>((r, _) => r.personnel());

final modulesPromoProvider = StreamProvider.autoDispose
    .family<List<ModuleModel>, Promo>(
        (ref, p) => ref.watch(repositoryProvider).modules(p));

final matieresPromoProvider = StreamProvider.autoDispose
    .family<List<MatiereModel>, Promo>(
        (ref, p) => ref.watch(repositoryProvider).matieresDe(p));
