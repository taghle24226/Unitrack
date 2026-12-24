import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/models/calendrier_model.dart';
import 'package:uni_track/models/note_model.dart';
import 'package:uni_track/models/promo.dart';
import 'package:uni_track/models/rendu_model.dart';
import 'package:uni_track/models/resultat_model.dart';
import 'package:uni_track/services/periode_notes.dart';
import 'package:uni_track/services/unitrack_repository.dart';

const annee = '2026-2027';

NoteModel note(double td, {String an = '', DateTime? modifiee}) => NoteModel(
    id: '',
    etudiantId: 'lea',
    matiereId: 'algo',
    td: td,
    anneeUniv: an,
    updatedAt: modifiee);

void main() {
  group('Notes d\'une année', () {
    double? retenue(List<NoteModel> notes, {Set<CleNote> deja = const {}}) =>
        notesDePeriode(notes, annee, dejaPubliees: deja)
            .retenues[('lea', 'algo')]
            ?.td;
    int ambigues(List<NoteModel> notes, {Set<CleNote> deja = const {}}) =>
        notesDePeriode(notes, annee, dejaPubliees: deja).ambigues.length;

    test('la même matière sur deux années : chacune sa note', () {
      final notes = [note(6, an: '2025-2026'), note(14, an: annee)];
      expect(retenue(notes), 14);
      expect(
          notesDePeriode(notes, '2025-2026').retenues[('lea', 'algo')]!.td, 6);
    });

    test('ancienne note modifiée cette année : retenue', () {
      expect(retenue([note(12, modifiee: DateTime(2026, 11, 3))]), 12);
    });

    test('ancienne note de l\'an passé : écartée sans doute', () {
      final notes = [note(12, modifiee: DateTime(2026, 3, 3))];
      expect(retenue(notes), isNull);
      expect(ambigues(notes), 0);
    });

    test('ancienne note sans date : jamais devinée', () {
      expect(retenue([note(12)]), isNull);
      expect(ambigues([note(12)]), 1);
    });

    test('redoublant : l\'ancienne note modifiée cette année reste ambiguë',
        () {
      final notes = [note(12, modifiee: DateTime(2026, 11, 3))];
      const deja = {('lea', 'algo')};
      expect(retenue(notes, deja: deja), isNull);
      expect(ambigues(notes, deja: deja), 1);
    });

    test('une nouvelle saisie remplace l\'ancienne note', () {
      final notes = [note(12), note(15, an: annee)];
      expect(retenue(notes), 15);
      expect(ambigues(notes), 0);
    });

    test('publier en septembre l\'année qui vient de finir', () {
      // Modifiée après la fin de 2025-2026 : on ne sait plus.
      final n = notesDePeriode(
          [note(12, modifiee: DateTime(2026, 9, 10))], '2025-2026');
      expect(n.retenues, isEmpty);
      expect(n.ambigues, hasLength(1));
    });
  });

  test('matières déjà publiées : par identifiant, ou par nom sur les anciens',
      () {
    ResultatModel r(String an, Map<String, dynamic> ligne) => ResultatModel(
        id: '',
        etudiantId: 'lea',
        semestre: 'S1',
        anneeUniv: an,
        moyenneGenerale: 7,
        mention: '',
        statut: 'Ajourné',
        publie: true,
        verrouille: true,
        lignes: [ligne]);
    expect(
        matieresDejaPubliees(
            [
              r('2025-2026', {'matiere': 'Algorithmique'}),
              r('2024-2025', {'matiere': 'Maths', 'matiereId': 'maths'}),
              r(annee, {'matiereId': 'reseaux'}),
            ],
            annee,
            {'algo': 'Algorithmique', 'reseaux': 'Réseaux'}),
        {('lea', 'algo'), ('lea', 'maths')});
  });

  test('saisir une note reprend les autres composantes de l\'ancienne',
      () async {
    final db = FakeFirebaseFirestore();
    final repo = UniTrackRepository(db, () => throw UnimplementedError(),
        institutionId: 'uni-a');
    await db.doc('institutions/uni-a/notes/algo_lea').set({
      'etudiantId': 'lea',
      'matiereId': 'algo',
      'td': 12,
      'tp': 13,
      'updatedAt': Timestamp.fromDate(DateTime(2026, 11)),
    });
    final ancienne = NoteModel.fromMap(
        (await db.doc('institutions/uni-a/notes/algo_lea').get()).data()!,
        'algo_lea');
    await repo.enregistrerNotes('algo', 'examen', {'lea': 9},
        annee: annee, reprises: {'lea': ancienne});
    final nouvelle =
        (await db.doc('institutions/uni-a/notes/algo_lea_$annee').get())
            .data()!;
    expect([nouvelle['td'], nouvelle['tp'], nouvelle['examen']], [12, 13, 9]);
    expect(nouvelle['anneeUniv'], annee);
    // L'ancien document reste intact : c'est le retour arrière.
    expect((await db.doc('institutions/uni-a/notes/algo_lea').get())['td'], 12);
    // Effacer une composante reprise ne la laisse pas revenir.
    await repo.enregistrerNotes('algo', 'td', {'lea': null},
        annee: annee, reprises: {'lea': ancienne});
    expect(
        (await db.doc('institutions/uni-a/notes/algo_lea_$annee').get())
            .data()!['td'],
        isNull);
  });

  test('semestre en cours', () {
    expect([
      for (final m in [9, 12, 1, 2, 6, 8])
        const CalendrierUniversitaire().semestre(DateTime(2026, m)).code
    ], [
      'S1', 'S1', 'S1', 'S2', 'S2', 'S2' //
    ]);
    expect(Semestre.anneePrecedente(annee), '2025-2026');
  });

  group('Ponctualité d\'un rendu', () {
    final echeance = DateTime(2026, 12, 24, 23, 59);
    PonctualiteRendu etat(DateTime? recu,
            {bool serveur = true,
            bool attente = false,
            StatutRendu statut = StatutRendu.rendu}) =>
        RenduModel(
          id: '',
          devoirId: 'd',
          etudiantId: 'lea',
          statut: statut,
          rendusAt: recu,
          horodatageServeur: serveur,
          enAttente: attente,
          // L'horloge de l'appareil, même fausse, ne change jamais la réponse.
          deposeLocalAt: DateTime(2020),
        ).ponctualite(echeance);

    test('à l\'instant exact de l\'échéance : à l\'heure', () {
      expect(etat(echeance), PonctualiteRendu.aLHeure);
      expect(etat(echeance.add(const Duration(milliseconds: 1))),
          PonctualiteRendu.enRetard);
    });
    test('pas encore reçu : en attente, même « avant » l\'échéance', () {
      expect(etat(null, attente: true), PonctualiteRendu.enAttente);
      expect(etat(DateTime(2026), attente: true), PonctualiteRendu.enAttente);
    });
    test('correction hors connexion : le rendu reste reçu', () {
      expect(etat(DateTime(2026), attente: true, statut: StatutRendu.corrige),
          PonctualiteRendu.aLHeure);
    });
    test('ancienne version : heure non vérifiée', () {
      expect(
          etat(DateTime(2026), serveur: false), PonctualiteRendu.nonVerifiee);
    });
  });
}
