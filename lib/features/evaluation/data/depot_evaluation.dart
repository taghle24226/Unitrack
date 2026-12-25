import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/depot.dart';
import '../../../models/absence_model.dart';
import '../../../models/config_calcul_model.dart';
import '../../../models/note_model.dart';
import '../../../models/resultat_model.dart';

/// Notes, absences, règles de calcul et résultats publiés.
mixin DepotEvaluation on Depot {
  // ── Notes ──────────────────────────────────────────────────────────────────

  Stream<List<NoteModel>> notesEtudiant(String uid) => liste(
      col('notes').where('etudiantId', isEqualTo: uid), NoteModel.fromMap);

  Stream<List<NoteModel>> notesMatiere(String matiereId) => liste(
      col('notes').where('matiereId', isEqualTo: matiereId), NoteModel.fromMap);

  /// Enregistre une colonne de notes ([champ] : `td`, `tp` ou `examen`) pour
  /// l'année [annee]. Une valeur `null` efface la note.
  ///
  /// [reprises] contient les anciennes notes sans année retenues pour [annee] :
  /// leurs autres composantes sont recopiées, pour que la nouvelle note soit
  /// complète. L'ancien document n'est pas modifié.
  Future<void> enregistrerNotes(
    String matiereId,
    String champ,
    Map<String, double?> parEtudiant, {
    required String annee,
    Map<String, NoteModel> reprises = const {},
  }) {
    assert(const {'td', 'tp', 'examen'}.contains(champ));
    final lot = db.batch();
    parEtudiant.forEach((uid, note) {
      final ancienne = reprises[uid];
      lot.set(
        col('notes').doc(NoteModel.idDoc(matiereId, uid, annee)),
        {
          'etudiantId': uid,
          'matiereId': matiereId,
          'anneeUniv': annee,
          if (ancienne?.td != null) 'td': ancienne!.td,
          if (ancienne?.tp != null) 'tp': ancienne!.tp,
          if (ancienne?.examen != null) 'examen': ancienne!.examen,
          champ: note ?? FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
    return lot.commit();
  }

  // ── Absences ───────────────────────────────────────────────────────────────

  Stream<List<AbsenceModel>> absencesEtudiant(String uid) => liste(
      col('absences').where('etudiantId', isEqualTo: uid),
      AbsenceModel.fromMap);

  Stream<List<AbsenceModel>> absencesMatiere(String matiereId) => liste(
      col('absences').where('matiereId', isEqualTo: matiereId),
      AbsenceModel.fromMap);

  static String idAbsence(String matiereId, DateTime date, String uid) {
    String d(int n) => n.toString().padLeft(2, '0');
    return '${matiereId}_${date.year}${d(date.month)}${d(date.day)}'
        '${d(date.hour)}${d(date.minute)}_$uid';
  }

  /// Enregistre l'appel complet d'une séance. [absents] associe chaque absent
  /// à « justifiée » ; les absences de [dejaSaisis] décochées sont retirées.
  Future<void> enregistrerAbsences({
    required String matiereId,
    required DateTime date,
    required Map<String, bool> absents,
    required Set<String> dejaSaisis,
  }) {
    final lot = db.batch();
    absents.forEach((uid, justifiee) {
      lot.set(
        col('absences').doc(idAbsence(matiereId, date, uid)),
        AbsenceModel(
          id: '',
          etudiantId: uid,
          matiereId: matiereId,
          date: date,
          justifiee: justifiee,
        ).toMap(),
      );
    });
    for (final uid in dejaSaisis.difference(absents.keys.toSet())) {
      lot.delete(col('absences').doc(idAbsence(matiereId, date, uid)));
    }
    return lot.commit();
  }

  // ── Configuration et résultats ─────────────────────────────────────────────

  DocumentReference<Map<String, dynamic>> get _config =>
      col('config_calcul').doc('defaut');

  Stream<ConfigCalculModel> configCalcul() => _config
      .snapshots()
      .map((d) => ConfigCalculModel.fromMap(d.data() ?? const {}));

  Future<void> enregistrerConfig(Map<String, dynamic> champs) =>
      _config.set(champs, SetOptions(merge: true));

  Stream<List<ResultatModel>> resultatsEtudiant(String uid) => liste(
        col('resultats')
            .where('etudiantId', isEqualTo: uid)
            .where('publie', isEqualTo: true),
        ResultatModel.fromMap,
      ).map((l) => l
        ..sort((a, b) => '${b.anneeUniv}${b.semestre}'
            .compareTo('${a.anneeUniv}${a.semestre}')));

  /// Résultats publiés d'un semestre pour une année, toutes promotions.
  Future<List<ResultatModel>> resultatsPublies(
      String annee, String semestre) async {
    final s = await col('resultats')
        .where('anneeUniv', isEqualTo: annee)
        .where('semestre', isEqualTo: semestre)
        .where('publie', isEqualTo: true)
        .get();
    return [for (final d in s.docs) ResultatModel.fromMap(d.data(), d.id)];
  }

  /// Notes et absences de plusieurs matières, pour le calcul des résultats.
  Future<(List<NoteModel>, List<AbsenceModel>)> notesEtAbsences(
      List<String> matiereIds) async {
    final notes = <NoteModel>[];
    final absences = <AbsenceModel>[];
    for (var i = 0; i < matiereIds.length; i += 30) {
      final ids = matiereIds.skip(i).take(30).toList();
      final (n, a) = await (
        col('notes').where('matiereId', whereIn: ids).get(),
        col('absences').where('matiereId', whereIn: ids).get(),
      ).wait;
      notes.addAll(n.docs.map((d) => NoteModel.fromMap(d.data(), d.id)));
      absences.addAll(a.docs.map((d) => AbsenceModel.fromMap(d.data(), d.id)));
    }
    return (notes, absences);
  }
}
