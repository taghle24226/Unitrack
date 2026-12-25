import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';
import '../../../models/user_model.dart';
import '../../auth/providers/session_provider.dart';
import '../../examens/examens.dart';
import '../domain/bilan_heures.dart';

/// Premier jour du mois affiché, à l'heure de l'établissement.
final moisHeuresProvider = StateProvider.autoDispose<DateTime>((ref) {
  final m = ref.watch(calendrierProvider).jour(ref.read(horlogeProvider)());
  return DateTime(m.year, m.month);
});

/// Bornes du mois [m], [au] exclu.
(DateTime, DateTime) bornesMois(CalendrierUniversitaire c, DateTime m) => (
      c.jour(c.aHeureLocale(DateTime.utc(m.year, m.month, 1, 12))),
      c.jour(c.aHeureLocale(DateTime.utc(m.year, m.month + 1, 1, 12))),
    );

CollectionReference<Map<String, dynamic>> _col(Ref ref, String nom) => ref
    .watch(firestoreProvider)
    .collection('institutions/${ref.watch(institutionIdProvider)}/$nom');

/// Heures déclarées du mois. [uid] vide : tout l'établissement.
final heuresMoisProvider =
    StreamProvider.autoDispose.family<List<Fiche>, String>((ref, uid) {
  if (ref.watch(institutionIdProvider).isEmpty) return Stream.value(const []);
  final (du, au) =
      bornesMois(ref.watch(calendrierProvider), ref.watch(moisHeuresProvider));
  Query<Map<String, dynamic>> q = _col(ref, 'heures');
  if (uid.isNotEmpty) q = q.where('uid', isEqualTo: uid);
  return q
      .where('date',
          isGreaterThanOrEqualTo: CalendrierUniversitaire.cleJour(du))
      .where('date', isLessThan: CalendrierUniversitaire.cleJour(au))
      .orderBy('date')
      .snapshots()
      .map((s) => [for (final d in s.docs) Fiche(d.id, d.data())]);
});

final obligationsProvider = StreamProvider.autoDispose<Map<String, Fiche>>(
    (ref) => _col(ref, 'charges')
        .snapshots()
        .map((s) => {for (final d in s.docs) d.id: Fiche(d.id, d.data())}));

final monObligationProvider = StreamProvider.autoDispose<Fiche?>((ref) {
  final uid = ref.watch(currentUserProvider).valueOrNull?.uid;
  return uid == null
      ? Stream.value(null)
      : _col(ref, 'charges')
          .doc(uid)
          .snapshots()
          .map((d) => d.exists ? Fiche(d.id, d.data()!) : null);
});

final mesIndisponibilitesProvider =
    StreamProvider.autoDispose<List<Fiche>>((ref) {
  final uid = ref.watch(currentUserProvider).valueOrNull?.uid;
  return uid == null
      ? Stream.value(const [])
      : _col(ref, 'indisponibilites')
          .doc(uid)
          .snapshots()
          .map((d) => Fiche(d.id, d.data() ?? const {}).fiches('plages'));
});

/// Bilans du mois de tous les enseignants, par identifiant.
final bilansProvider =
    Provider.autoDispose<AsyncValue<Map<String, BilanHeures>>>((ref) {
  final semaines = ref.watch(semainesProvider);
  final matieres = ref.watch(toutesLesMatieresProvider);
  final heures = ref.watch(heuresMoisProvider(''));
  final examens = ref.watch(examensProvider);
  final obligations = ref.watch(obligationsProvider);
  final personnel = ref.watch(personnelProvider);
  final c = ref.watch(calendrierProvider);
  final (du, au) = bornesMois(c, ref.watch(moisHeuresProvider));
  return combiner(
      [semaines, matieres, heures, examens, obligations, personnel],
      () => {
            for (final uid in {
              for (final p in personnel.requireValue)
                if (p.role == UserRole.enseignant) p.uid,
              for (final m in matieres.requireValue)
                if (m.enseignantId.isNotEmpty) m.enseignantId,
              for (final h in heures.requireValue) h.texte('uid'),
            })
              uid: BilanHeures.calculer(
                  uid: uid,
                  semaines: semaines.requireValue,
                  matieres: matieres.requireValue,
                  calendrier: c,
                  du: du,
                  au: au,
                  maintenant: ref.read(horlogeProvider)(),
                  heures: heures.requireValue,
                  examens: examens.requireValue,
                  obligation: obligations.requireValue[uid]),
          });
});

final monBilanProvider = Provider.autoDispose<AsyncValue<BilanHeures>>((ref) {
  final uid = ref.watch(currentUserProvider).valueOrNull?.uid ?? '';
  final semaines = ref.watch(semainesProvider);
  final matieres = ref.watch(matieresEnseignantProvider);
  final heures = ref.watch(heuresMoisProvider(uid));
  final examens = ref.watch(examensProvider);
  final obligation = ref.watch(monObligationProvider);
  final c = ref.watch(calendrierProvider);
  final (du, au) = bornesMois(c, ref.watch(moisHeuresProvider));
  return combiner(
      [semaines, matieres, heures, examens, obligation],
      () => BilanHeures.calculer(
          uid: uid,
          semaines: semaines.requireValue,
          matieres: matieres.requireValue,
          calendrier: c,
          du: du,
          au: au,
          maintenant: ref.read(horlogeProvider)(),
          heures: heures.requireValue,
          examens: examens.requireValue,
          obligation: obligation.requireValue));
});
