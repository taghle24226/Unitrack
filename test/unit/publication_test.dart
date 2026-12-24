import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/models/publication_model.dart';
import 'package:uni_track/models/resultat_model.dart';
import 'package:uni_track/models/user_model.dart';
import 'package:uni_track/services/publication_service.dart';

const annee = '2026-2027';
final id = PublicationModel.idPour(annee, 'S1', 'RSS_L2');

UserModel agent(String uid) => UserModel(
    uid: uid,
    email: '$uid@unitrack.test',
    nom: 'Agent',
    prenom: uid,
    role: UserRole.scolarite,
    filiere: '',
    niveau: '',
    createdAt: DateTime(2026));

List<ResultatModel> resultats(int n, {double moyenne = 12}) => [
      for (var i = 0; i < n; i++)
        ResultatModel(
          id: '',
          etudiantId: 'e$i',
          semestre: 'S1',
          anneeUniv: annee,
          moyenneGenerale: moyenne,
          mention: 'Assez Bien',
          statut: 'Admis',
          publie: true,
          verrouille: true,
        ),
    ];

void main() {
  late FakeFirebaseFirestore db;
  setUp(() => db = FakeFirebaseFirestore());

  Future<PublicationModel> publier(
    List<ResultatModel> r, {
    String uid = 'claire',
    int vue = 0,
    String motif = '',
    bool reprendre = false,
    List<ResultatModel> anciens = const [],
    Future<void> Function(int)? avantLot,
  }) =>
      (PublicationService(db, 'uni-a')..avantLot = avantLot).publier(
        anneeUniv: annee,
        semestre: 'S1',
        promoId: 'RSS_L2',
        resultats: r,
        auteur: agent(uid),
        versionVue: vue,
        motif: motif,
        reprendre: reprendre,
        anciens: anciens,
      );
  Future<List<ResultatModel>> visibles() async => [
        for (final d in (await db
                .collection('institutions/uni-a/resultats')
                .where('publie', isEqualTo: true)
                .get())
            .docs)
          ResultatModel.fromMap(d.data(), d.id),
      ];

  test('première publication : version 1, visible et complète', () async {
    final p = await publier(resultats(3));
    expect(
        (p.version, p.versionFinale, p.etat), (1, 1, EtatPublication.finale));
    expect((await visibles()).map((r) => r.version), [1, 1, 1]);
  });

  test('401 résultats : une panne entre deux lots ne montre rien', () async {
    await expectLater(
      publier(resultats(401),
          avantLot: (lot) async => lot == 1 ? throw StateError('panne') : null),
      throwsStateError,
    );
    expect(await visibles(), isEmpty);
    // Identifiable…
    final p = (await PublicationService(db, 'uni-a').publication(id).first)!;
    expect((p.interrompue, p.total, p.versionFinale), (true, 401, 0));
    // … non reprise par accident…
    await expectLater(
        publier(resultats(401)), throwsA(isA<PublicationInachevee>()));
    // … et récupérable par un autre agent.
    await publier(resultats(401), uid: 'marc', reprendre: true);
    expect(await visibles(), hasLength(401));
  });

  test('reprise avec moins d\'étudiants : pas de reste de la tentative',
      () async {
    await expectLater(
      publier(resultats(401),
          avantLot: (lot) async => lot == 1 ? throw StateError('panne') : null),
      throwsStateError,
    );
    await publier(resultats(10), reprendre: true);
    expect(await visibles(), hasLength(10));
    expect(await PublicationService(db, 'uni-a').resultatsVersion(id, 1),
        hasLength(10));
  });

  test('double clic : une seule publication', () async {
    final issues = await Future.wait([
      for (var i = 0; i < 2; i++)
        publier(resultats(5))
            .then<Object>((p) => p, onError: (e) => e as Object),
    ]);
    expect(issues.whereType<PublicationModel>(), hasLength(1));
    expect(issues.whereType<PublicationRefusee>(), hasLength(1));
    expect((await visibles()).map((r) => r.version).toSet(), {1});
  });

  test('rectifier : motif exigé, historique conservé', () async {
    await publier(resultats(2));
    await expectLater(
        publier(resultats(2), vue: 1), throwsA(isA<MotifRequis>()));
    final p = await publier(resultats(2, moyenne: 14),
        vue: 1, motif: 'Note de TP oubliée', uid: 'marc');
    expect(p.version, 2);
    expect((await visibles()).map((r) => r.moyenneGenerale), [14, 14]);
    final service = PublicationService(db, 'uni-a');
    expect((await service.resultatsVersion(id, 1)).first.moyenneGenerale, 12);
    final [v2, v1] = await service.historique(id).first;
    expect((v2.motif, v2.auteurNom), ('Note de TP oubliée', 'marc Agent'));
    expect((v1.version, v1.auteurNom), (1, 'claire Agent'));
  });

  test('un aperçu périmé n\'écrase pas la version d\'un collègue', () async {
    await publier(resultats(1));
    await publier(resultats(1, moyenne: 13), vue: 1, motif: 'Correction');
    await expectLater(publier(resultats(1), vue: 1, motif: 'Autre correction'),
        throwsA(isA<VersionDepassee>().having((e) => e.version, 'version', 2)));
    expect((await visibles()).single.moyenneGenerale, 13);
  });

  test('pendant une rectification, l\'ancienne version reste visible',
      () async {
    await publier(resultats(2));
    await expectLater(
        publier(resultats(2, moyenne: 5),
            vue: 1,
            motif: 'Correction',
            avantLot: (_) async => throw StateError('panne')),
        throwsStateError);
    expect((await visibles()).map((r) => r.moyenneGenerale), [12, 12]);
  });

  test('agent dépossédé pendant l\'envoi : il ne publie pas', () async {
    final attente = Completer<void>();
    final lent =
        publier(resultats(2, moyenne: 5), avantLot: (_) => attente.future);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await publier(resultats(2), uid: 'marc', reprendre: true);
    final echec = expectLater(lent, throwsA(isA<PublicationRefusee>()));
    attente.complete();
    await echec;
    expect((await visibles()).map((r) => r.moyenneGenerale), [12, 12]);
  });

  test('résultats d\'avant l\'historique : conservés comme version 1',
      () async {
    final anciens = resultats(2, moyenne: 9);
    for (final r in anciens) {
      await db
          .doc('institutions/uni-a/resultats/${annee}_S1_${r.etudiantId}')
          .set(r.toMap());
    }
    await expectLater(publier(resultats(2), vue: 1, anciens: anciens),
        throwsA(isA<MotifRequis>()));
    final p = await publier(resultats(2),
        vue: 1, anciens: anciens, motif: 'Rattrapage saisi');
    expect(p.version, 2);
    final service = PublicationService(db, 'uni-a');
    expect(
        (await service.resultatsVersion(id, 1)).map((r) => r.moyenneGenerale),
        [9, 9]);
    expect((await service.historique(id).first).last.anterieure, isTrue);
  });
}
