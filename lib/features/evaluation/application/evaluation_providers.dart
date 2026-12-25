import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/contexte_provider.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../models/absence_model.dart';
import '../../../models/config_calcul_model.dart';
import '../../../models/matiere_model.dart';
import '../../../models/note_model.dart';
import '../../../models/publication_model.dart';
import '../../../models/resultat_model.dart';
import '../../../services/calcul_service.dart';
import '../../../services/periode_notes.dart';
import '../../../services/publication_service.dart';
import '../../etablissements/application/etablissement_providers.dart';

final publicationServiceProvider = Provider((ref) => PublicationService(
    ref.watch(firestoreProvider), ref.watch(institutionIdProvider)));

final calculProvider = Provider((_) => CalculService());

final mesNotesProvider = parUid<NoteModel>((r, u) => r.notesEtudiant(u));

final mesAbsencesProvider =
    parUid<AbsenceModel>((r, u) => r.absencesEtudiant(u));

final mesResultatsProvider =
    parUid<ResultatModel>((r, u) => r.resultatsEtudiant(u));

final configCalculProvider = StreamProvider.autoDispose<ConfigCalculModel>(
    (ref) => uidOuvert(ref) == null
        ? Stream.value(ConfigCalculModel.parDefaut())
        : ref.watch(repositoryProvider).configCalcul());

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
  final calendrier = ref.watch(semestreCalendrierProvider);
  return disponibles.isEmpty || disponibles.contains(calendrier)
      ? calendrier
      : disponibles.last;
});

/// Choix de l'étudiant, commun aux notes, aux objectifs et au simulateur.
/// Oublié au changement de compte.
final periodeChoisieProvider = StateProvider<String?>((ref) {
  uidOuvert(ref);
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

final notesMatiereProvider = StreamProvider.autoDispose
    .family<List<NoteModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).notesMatiere(id));

final absencesMatiereProvider = StreamProvider.autoDispose
    .family<List<AbsenceModel>, String>(
        (ref, id) => ref.watch(repositoryProvider).absencesMatiere(id));

final publicationProvider = StreamProvider.autoDispose
    .family<PublicationModel?, String>(
        (ref, id) => ref.watch(publicationServiceProvider).publication(id));

final historiquePublicationProvider = StreamProvider.autoDispose
    .family<List<VersionPublication>, String>(
        (ref, id) => ref.watch(publicationServiceProvider).historique(id));
