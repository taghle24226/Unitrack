import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/devoir_model.dart';
import '../../models/matiere_model.dart';
import '../../models/promo.dart';
import '../../models/publication_model.dart';
import '../../models/rendu_model.dart';
import '../../models/seance.dart';
import '../../models/user_model.dart';
import '../../services/agenda.dart';
import '../../services/conflits_edt.dart';
import '../listes/liste_serveur.dart';
import 'donnees_providers.dart';

/// Heure courante, rafraîchie chaque minute tant qu'un écran l'affiche.
final minuteProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  final horloge = ref.watch(horlogeProvider);
  yield horloge();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => horloge());
});

DateTime _maintenant(Ref ref) =>
    ref.watch(minuteProvider).valueOrNull ?? ref.read(horlogeProvider)();

// ── Étudiant ─────────────────────────────────────────────────────────────────

final maSemaineProvider = Provider.autoDispose<AsyncValue<Semaine>>((ref) => ref
    .watch(monEdtProvider)
    .whenData((e) => SemaineType.depuisCreneaux(e?.creneaux ?? const [])));

final monProchainCoursProvider =
    Provider.autoDispose<AsyncValue<SeancePrevue?>>((ref) {
  final maintenant = _maintenant(ref);
  final calendrier = ref.watch(calendrierProvider);
  return ref
      .watch(maSemaineProvider)
      .whenData((s) => Agenda.prochaine(s, maintenant, calendrier));
});

final devoirsARendreProvider =
    Provider.autoDispose<AsyncValue<List<DevoirModel>>>((ref) {
  final devoirs = ref.watch(mesDevoirsProvider);
  final rendus = ref.watch(mesRendusProvider);
  final maintenant = _maintenant(ref);
  return combiner(
      [devoirs, rendus],
      () => Agenda.aRendre(
          devoirs.requireValue, rendus.requireValue, maintenant));
});

// ── Enseignant ───────────────────────────────────────────────────────────────

final semaineEnseignantProvider =
    Provider.autoDispose<AsyncValue<Semaine>>((ref) {
  final matieres = ref.watch(matieresEnseignantProvider);
  final edts = ref.watch(tousLesEdtProvider);
  return combiner(
      [matieres, edts],
      () => SemaineType.pourMatieres(
          edts.requireValue, {for (final m in matieres.requireValue) m.id}));
});

final prochaineSeanceEnseignantProvider =
    Provider.autoDispose<AsyncValue<SeancePrevue?>>((ref) {
  final maintenant = _maintenant(ref);
  final calendrier = ref.watch(calendrierProvider);
  return ref
      .watch(semaineEnseignantProvider)
      .whenData((s) => Agenda.prochaine(s, maintenant, calendrier));
});

/// Les plus anciens d'abord : ce sont eux qui attendent depuis longtemps.
final rendusACorrigerProvider =
    Provider.autoDispose<AsyncValue<List<RenduModel>>>((ref) => ref
        .watch(rendusEnseignantProvider)
        .whenData((l) => [
              for (final r in l)
                if (r.statut == StatutRendu.rendu) r,
            ]..sort((a, b) => (a.rendusAt ?? DateTime(9999))
                .compareTo(b.rendusAt ?? DateTime(9999)))));

// ── Scolarité ────────────────────────────────────────────────────────────────

/// Demandes d'accès à l'établissement.
final membresEnAttente =
    RequeteListe('members', filtres: const {'statut': 'enAttente'});

/// Les demandes à traiter, les plus anciennes d'abord. Le total vient de
/// [totalListeProvider] : la page s'arrête à cinquante.
final comptesEnAttenteProvider =
    Provider.autoDispose<AsyncValue<List<UserModel>>>((ref) => ref
        .watch(pageListeProvider(
            (requete: membresEnAttente, apres: null, parPage: 50)))
        .whenData((p) => [
              for (final f in p.fiches) UserModel.fromMap(f.donnees, uid: f.id),
            ]..sort((a, b) => a.createdAt.compareTo(b.createdAt))));

final toutesLesMatieresProvider =
    StreamProvider.autoDispose<List<MatiereModel>>(
        (ref) => ref.watch(repositoryProvider).toutesLesMatieres());

final semainesProvider = Provider.autoDispose<AsyncValue<Map<String, Semaine>>>(
    (ref) => ref.watch(tousLesEdtProvider).whenData((l) => {
          for (final e in l) e.id: SemaineType.depuisCreneaux(e.creneaux),
        }));

final conflitsProvider =
    Provider.autoDispose<AsyncValue<List<ConflitEdt>>>((ref) {
  final semaines = ref.watch(semainesProvider);
  final matieres = ref.watch(toutesLesMatieresProvider);
  return combiner(
      [semaines, matieres],
      () => detecterConflits(semaines.requireValue, matieres.requireValue,
          ref.watch(calendrierProvider)));
});

final publicationsAnneeProvider =
    StreamProvider.autoDispose<List<PublicationModel>>((ref) => ref
        .watch(publicationServiceProvider)
        .publications(ref.watch(anneeEnCoursProvider)));

/// Promotion et semestre dont les résultats restent à vérifier.
typedef ResultatsAVerifier = ({
  Promo promo,
  String semestre,
  PublicationModel? publication
});

/// Promotions ayant des matières au semestre en cours et aucun résultat publié,
/// et publications interrompues. Les premières à traiter viennent en tête.
final resultatsAVerifierProvider =
    Provider.autoDispose<AsyncValue<List<ResultatsAVerifier>>>((ref) {
  final matieres = ref.watch(toutesLesMatieresProvider);
  final publications = ref.watch(publicationsAnneeProvider);
  final semestre = ref.watch(semestreCalendrierProvider);
  return combiner([matieres, publications], () {
    final parCle = {
      for (final p in publications.requireValue) (p.promoId, p.semestre): p,
    };
    final cles = {
      for (final m in matieres.requireValue)
        if (m.semestre == semestre) (m.promoId, semestre),
      for (final p in publications.requireValue)
        if (p.interrompue) (p.promoId, p.semestre),
    };
    return [
      for (final (promoId, s) in cles)
        if (Promo.depuisId(promoId) case final promo?)
          if (parCle[(promoId, s)] case final p
              when p == null || p.interrompue || p.versionFinale == 0)
            (promo: promo, semestre: s, publication: p),
    ]..sort((a, b) {
        final ia = a.publication?.interrompue ?? false;
        final ib = b.publication?.interrompue ?? false;
        if (ia != ib) return ia ? -1 : 1;
        return a.promo.id.compareTo(b.promo.id);
      });
  });
});
