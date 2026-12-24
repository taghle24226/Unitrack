import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/langue.dart';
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
import '../../models/publication_model.dart';
import '../../models/rendu_model.dart';
import '../../models/resultat_model.dart';
import '../../models/salle_chat_model.dart';
import '../../models/user_model.dart';
import '../../services/calcul_service.dart';
import '../../services/periode_notes.dart';
import '../../services/publication_service.dart';
import '../../services/unitrack_repository.dart';
import 'firebase_providers.dart';

final repositoryProvider = Provider(
  (ref) => UniTrackRepository(
    ref.watch(firestoreProvider),
    () => ref.read(storageProvider),
  ),
);

final publicationServiceProvider =
    Provider((ref) => PublicationService(ref.watch(firestoreProvider)));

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

/// Combine plusieurs flux : erreur si l'un échoue, chargement si l'un attend.
AsyncValue<T> combiner<T>(
    List<AsyncValue<Object?>> sources, T Function() calcul) {
  for (final s in sources) {
    if (s.hasError && !s.hasValue) return AsyncError(s.error!, s.stackTrace!);
  }
  if (sources.any((s) => !s.hasValue)) return const AsyncLoading();
  return AsyncData(calcul());
}

// ── Période ──────────────────────────────────────────────────────────────────

/// Remplacée dans les tests pour figer la date.
final horlogeProvider = Provider<DateTime Function()>((_) => DateTime.now);

final anneeEnCoursProvider = Provider<String>(
    (ref) => Semestre.anneeUniversitaire(ref.watch(horlogeProvider)()));

/// Vue de toute l'année, toujours présentée sous ce nom.
const periodeAnnee = 'annee';

/// Semestres pour lesquels l'étudiant a des matières.
final semestresProvider = Provider.autoDispose<List<String>>((ref) => {
      for (final m in ref.watch(mesMatieresProvider).valueOrNull ??
          const <MatiereModel>[])
        m.semestre,
    }.toList()
      ..sort());

/// Semestre en cours, ou le plus proche pour lequel il existe des matières.
final semestreEnCoursProvider = Provider.autoDispose<String>((ref) {
  final disponibles = ref.watch(semestresProvider);
  final calendrier = Semestre.enCours(ref.watch(horlogeProvider)());
  return disponibles.isEmpty || disponibles.contains(calendrier)
      ? calendrier
      : disponibles.last;
});

/// Choix de l'étudiant, commun aux notes, aux objectifs et au simulateur.
/// Oublié au changement de compte.
final periodeChoisieProvider = StateProvider<String?>((ref) {
  _uid(ref);
  return null;
});

final periodeProvider = Provider.autoDispose<String>((ref) {
  final choix = ref.watch(periodeChoisieProvider);
  final disponibles = ref.watch(semestresProvider);
  final valide = disponibles.contains(choix) ||
      (choix == periodeAnnee && disponibles.length > 1);
  return valide ? choix! : ref.watch(semestreEnCoursProvider);
});

/// Une matière avec la note et la moyenne provisoire de l'étudiant.
class LigneNote {
  final MatiereModel matiere;
  final NoteModel? note;
  final double? moyenne;

  /// Il existe une note sans année, dont on ne sait pas si elle est de cette
  /// année. Elle n'est pas comptée.
  final bool aConfirmer;

  const LigneNote(this.matiere, this.note, this.moyenne,
      {this.aConfirmer = false});
}

/// Notes de l'année en cours pour un semestre, ou pour l'année entière.
class Releve {
  final String periode;
  final List<LigneNote> lignes;

  /// Moyenne provisoire pondérée, `null` sans aucune note.
  final double? moyenne;
  final ConfigCalculModel config;

  /// Toutes les notes attendues sont saisies.
  final bool complet;

  const Releve({
    required this.periode,
    required this.lignes,
    required this.moyenne,
    required this.config,
    required this.complet,
  });
}

/// Le paramètre est un semestre (« S1 ») ou [periodeAnnee].
final releveProvider =
    Provider.autoDispose.family<AsyncValue<Releve>, String>((ref, periode) {
  final matieres = ref.watch(mesMatieresProvider);
  final notes = ref.watch(mesNotesProvider);
  final config = ref.watch(configCalculProvider);
  final resultats = ref.watch(mesResultatsProvider);
  final calcul = ref.watch(calculProvider);
  final annee = ref.watch(anneeEnCoursProvider);
  return combiner([matieres, notes, config, resultats], () {
    final toutes = matieres.requireValue;
    final (:retenues, :ambigues) = notesDePeriode(
      notes.requireValue,
      annee,
      dejaPubliees: matieresDejaPubliees(
          resultats.requireValue, annee, {for (final m in toutes) m.id: m.nom}),
    );
    final parMatiere = {for (final n in retenues.values) n.matiereId: n};
    final douteuses = {for (final n in ambigues) n.matiereId};
    final lignes = [
      for (final m in toutes)
        if (periode == periodeAnnee || m.semestre == periode)
          LigneNote(
            m,
            parMatiere[m.id],
            calcul.moyenneProvisoire(parMatiere[m.id], m, config.requireValue),
            aConfirmer: douteuses.contains(m.id),
          ),
    ];
    return Releve(
      periode: periode,
      lignes: lignes,
      moyenne: calcul.moyenneGenerale(
          lignes.map((l) => (l.moyenne, l.matiere.coefficient))),
      config: config.requireValue,
      complet: lignes.isNotEmpty &&
          lignes.every((l) => !calcul.notesManquantes(l.note, l.matiere)),
    );
  });
});

/// Chiffres du tableau de bord et du profil étudiant.
typedef SyntheseEtudiant = ({
  /// Semestre auquel se rapporte la moyenne.
  String semestre,
  double? moyenne,

  /// Crédits du semestre en cours, `null` tant qu'il n'est pas publié.
  int? creditsSemestre,
  int creditsCumules,

  /// Absences de l'année universitaire.
  int absences,
});

final syntheseProvider =
    Provider.autoDispose<AsyncValue<SyntheseEtudiant>>((ref) {
  final semestre = ref.watch(semestreEnCoursProvider);
  final annee = ref.watch(anneeEnCoursProvider);
  final releve = ref.watch(releveProvider(semestre));
  final absences = ref.watch(mesAbsencesProvider);
  final resultats = ref.watch(mesResultatsProvider);
  final calcul = ref.watch(calculProvider);
  return combiner([releve, absences, resultats], () {
    final publies = resultats.requireValue;
    return (
      semestre: semestre,
      moyenne: releve.requireValue.moyenne,
      creditsSemestre: publies
          .where((r) => r.semestre == semestre && r.anneeUniv == annee)
          .firstOrNull
          ?.credits,
      creditsCumules: calcul.creditsCumules(publies),
      absences: absences.requireValue.where((a) => a.anneeUniv == annee).length,
    );
  });
});

// ── Enseignant ───────────────────────────────────────────────────────────────

final matieresEnseignantProvider =
    _parUid<MatiereModel>((r, u) => r.matieresEnseignant(u));
final rendusEnseignantProvider =
    _parUid<RenduModel>((r, u) => r.rendusEnseignant(u));
final devoirsEnseignantProvider =
    _parUid<DevoirModel>((r, u) => r.devoirsEnseignant(u));

/// Échéance de chaque devoir de l'enseignant.
final echeancesProvider = Provider.autoDispose<Map<String, DateTime>>((ref) => {
      for (final d in ref.watch(devoirsEnseignantProvider).valueOrNull ??
          const <DevoirModel>[])
        d.id: d.deadline,
    });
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

final publicationProvider = StreamProvider.autoDispose
    .family<PublicationModel?, String>(
        (ref, id) => ref.watch(publicationServiceProvider).publication(id));

final historiquePublicationProvider = StreamProvider.autoDispose
    .family<List<VersionPublication>, String>(
        (ref, id) => ref.watch(publicationServiceProvider).historique(id));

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
      salle(
          'promo_${promo.id}',
          t('Promo {niveau} {filiere}',
              {'niveau': promo.niveau, 'filiere': promo.filiere}),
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
