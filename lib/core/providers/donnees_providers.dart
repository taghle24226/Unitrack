import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/absence_model.dart';
import '../../models/config_calcul_model.dart';
import '../../models/cours_model.dart';
import '../../models/devoir_model.dart';
import '../../models/edt_model.dart';
import '../../models/matiere_model.dart';
import '../../models/message_model.dart';
import '../../models/module_model.dart';
import '../../models/note_model.dart';
import '../../models/promo.dart';
import '../../models/rendu_model.dart';
import '../../models/resultat_model.dart';
import '../../models/salle_chat_model.dart';
import '../../models/user_model.dart';
import '../../services/calcul_service.dart';
import '../../services/unitrack_repository.dart';
import 'firebase_providers.dart';

final repositoryProvider = Provider(
  (ref) => UniTrackRepository(
    ref.watch(firestoreProvider),
    () => ref.read(storageProvider),
  ),
);

final calculProvider = Provider((_) => CalculService());

/// Tous les flux dépendent du compte connecté : ils sont fermés et vidés au
/// changement de compte, et n'écoutent que tant qu'un écran les utilise.
String? _uid(Ref ref) =>
    ref.watch(currentUserProvider.select((u) => u.valueOrNull?.uid));

final promoProvider = Provider<Promo?>((ref) =>
    ref.watch(currentUserProvider.select((u) => Promo.de(u.valueOrNull))));

AutoDisposeStreamProvider<List<T>> _parUid<T>(
  Stream<List<T>> Function(UniTrackRepository repo, String uid) lire,
) =>
    StreamProvider.autoDispose((ref) {
      final uid = _uid(ref);
      return uid == null
          ? Stream.value(const [])
          : lire(ref.watch(repositoryProvider), uid);
    });

AutoDisposeStreamProvider<List<T>> _parPromo<T>(
  Stream<List<T>> Function(UniTrackRepository repo, Promo promo) lire,
) =>
    StreamProvider.autoDispose((ref) {
      final promo = ref.watch(promoProvider);
      return promo == null
          ? Stream.value(const [])
          : lire(ref.watch(repositoryProvider), promo);
    });

// ── Étudiant ─────────────────────────────────────────────────────────────────

final mesMatieresProvider = _parPromo<MatiereModel>((r, p) => r.matieresDe(p));
final mesDevoirsProvider = _parPromo<DevoirModel>((r, p) => r.devoirsDe(p));
final mesSallesProvider = _parPromo<SalleChatModel>((r, p) => r.salles(p));
final mesNotesProvider = _parUid<NoteModel>((r, u) => r.notesEtudiant(u));
final mesAbsencesProvider =
    _parUid<AbsenceModel>((r, u) => r.absencesEtudiant(u));
final mesRendusProvider = _parUid<RenduModel>((r, u) => r.rendusEtudiant(u));
final mesResultatsProvider =
    _parUid<ResultatModel>((r, u) => r.resultatsEtudiant(u));

final monEdtProvider = StreamProvider.autoDispose<EdtModel?>((ref) {
  final promo = ref.watch(promoProvider);
  return promo == null
      ? Stream.value(null)
      : ref.watch(repositoryProvider).edt(promo);
});

final coursPubliesProvider = StreamProvider.autoDispose
    .family<List<CoursModel>, String>((ref, matiereId) =>
        ref.watch(repositoryProvider).coursPublies(matiereId));

final configCalculProvider = StreamProvider.autoDispose<ConfigCalculModel>(
    (ref) => _uid(ref) == null
        ? Stream.value(ConfigCalculModel.parDefaut())
        : ref.watch(repositoryProvider).configCalcul());

/// Une matière avec la note et la moyenne provisoire de l'étudiant.
class LigneNote {
  final MatiereModel matiere;
  final NoteModel? note;
  final double? moyenne;
  const LigneNote(this.matiere, this.note, this.moyenne);
}

/// Combine plusieurs flux : erreur si l'un échoue, chargement si l'un attend.
AsyncValue<T> combiner<T>(
    List<AsyncValue<Object?>> sources, T Function() calcul) {
  for (final s in sources) {
    if (s.hasError && !s.hasValue) return AsyncError(s.error!, s.stackTrace!);
  }
  if (sources.any((s) => !s.hasValue)) return const AsyncLoading();
  return AsyncData(calcul());
}

final releveProvider = Provider.autoDispose<AsyncValue<List<LigneNote>>>((ref) {
  final matieres = ref.watch(mesMatieresProvider);
  final notes = ref.watch(mesNotesProvider);
  final config = ref.watch(configCalculProvider);
  final calcul = ref.watch(calculProvider);
  return combiner([matieres, notes, config], () {
    final parMatiere = {for (final n in notes.requireValue) n.matiereId: n};
    return [
      for (final m in matieres.requireValue)
        LigneNote(
          m,
          parMatiere[m.id],
          calcul.moyenneProvisoire(parMatiere[m.id], m, config.requireValue),
        ),
    ];
  });
});

/// Chiffres du tableau de bord et du profil étudiant.
typedef SyntheseEtudiant = ({double? moyenne, int credits, int absences});

final syntheseProvider =
    Provider.autoDispose<AsyncValue<SyntheseEtudiant>>((ref) {
  final releve = ref.watch(releveProvider);
  final absences = ref.watch(mesAbsencesProvider);
  final resultats = ref.watch(mesResultatsProvider);
  return combiner([releve, absences, resultats], () {
    final lignes = releve.requireValue;
    return (
      moyenne: ref.watch(calculProvider).moyenneGenerale(
          lignes.map((l) => (l.moyenne, l.matiere.coefficient))),
      credits: resultats.requireValue.fold(0, (s, r) => s + r.credits),
      absences: absences.requireValue.length,
    );
  });
});

// ── Enseignant ───────────────────────────────────────────────────────────────

final matieresEnseignantProvider =
    _parUid<MatiereModel>((r, u) => r.matieresEnseignant(u));
final rendusEnseignantProvider =
    _parUid<RenduModel>((r, u) => r.rendusEnseignant(u));
final coursEnseignantProvider =
    _parUid<CoursModel>((r, u) => r.coursEnseignant(u));
final tousLesEdtProvider = _parUid<EdtModel>((r, _) => r.tousLesEdt());

final etudiantsPromoProvider = StreamProvider.autoDispose
    .family<List<UserModel>, Promo>((ref, promo) => _uid(ref) == null
        ? Stream.value(const [])
        : ref.watch(repositoryProvider).etudiantsDe(promo));

final notesMatiereProvider = StreamProvider.autoDispose
    .family<List<NoteModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).notesMatiere(id));

final absencesMatiereProvider = StreamProvider.autoDispose
    .family<List<AbsenceModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).absencesMatiere(id));

// ── Scolarité ────────────────────────────────────────────────────────────────

final etudiantsProvider = _parUid<UserModel>((r, _) => r.etudiants());
final personnelProvider = _parUid<UserModel>((r, _) => r.personnel());

final modulesPromoProvider = StreamProvider.autoDispose
    .family<List<ModuleModel>, Promo>(
        (ref, p) => ref.watch(repositoryProvider).modules(p));

final matieresPromoProvider = StreamProvider.autoDispose
    .family<List<MatiereModel>, Promo>(
        (ref, p) => ref.watch(repositoryProvider).matieresDe(p));

final edtPromoProvider = StreamProvider.autoDispose
    .family<EdtModel?, Promo>((ref, p) => ref.watch(repositoryProvider).edt(p));

// ── Messagerie ───────────────────────────────────────────────────────────────

final messagesProvider = StreamProvider.autoDispose
    .family<List<MessageModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).messages(id));

final sallesLuesProvider =
    StreamProvider.autoDispose<Map<String, DateTime>>((ref) {
  final uid = _uid(ref);
  return uid == null
      ? Stream.value(const {})
      : ref.watch(repositoryProvider).sallesLues(uid);
});

/// Salle de promotion, une salle par matière, puis les groupes de révision.
/// Les deux premières existent dès que la promotion et ses matières existent.
final sallesProvider =
    Provider.autoDispose<AsyncValue<List<SalleChatModel>>>((ref) {
  final promo = ref.watch(promoProvider);
  final salles = ref.watch(mesSallesProvider);
  final matieres = ref.watch(mesMatieresProvider);
  return combiner([salles, matieres], () {
    if (promo == null) return const <SalleChatModel>[];
    final connues = {for (final s in salles.requireValue) s.id: s};
    SalleChatModel salle(String id, String nom, TypeSalle type) =>
        connues.remove(id) ??
        SalleChatModel(
          id: id,
          nom: nom,
          type: type,
          niveau: promo.niveau,
          filiere: promo.filiere,
          membres: const [],
          accesNiveauxRequis: const [],
        );
    final liste = [
      salle('promo_${promo.id}', 'Promo ${promo.niveau} ${promo.filiere}',
          TypeSalle.promo),
      for (final m in matieres.requireValue)
        salle('matiere_${m.id}', m.nom, TypeSalle.matiere),
      ...connues.values,
    ];
    final origine = DateTime(1970);
    return liste
      ..sort((a, b) => (b.dernierMessageAt ?? origine)
          .compareTo(a.dernierMessageAt ?? origine));
  });
});

bool salleNonLue(
    SalleChatModel salle, String? uid, Map<String, DateTime> lues) {
  final dernier = salle.dernierMessageAt;
  if (dernier == null || salle.dernierAuteurId == uid) return false;
  final lu = lues[salle.id];
  return lu == null || dernier.isAfter(lu);
}
