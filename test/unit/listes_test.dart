import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/listes/depot_listes.dart';
import 'package:uni_track/core/listes/fil_pagine.dart';
import 'package:uni_track/core/listes/normaliser.dart';
import 'package:uni_track/core/listes/requete_liste.dart';

void main() {
  test('la saisie est préparée comme sur le serveur', () {
    final cas =
        jsonDecode(File('test/donnees/recherche.json').readAsStringSync())
            as Map;
    for (final e in cas.entries) {
      expect(normaliser(e.key as String), e.value, reason: '${e.key}');
    }
    expect(motCle('x' * 60).length, 40);
  });

  test('chaque filtre d\'une liste a son index avec le tri', () {
    final fichier =
        jsonDecode(File('firestore.indexes.json').readAsStringSync()) as Map;
    final presents = {
      for (final i in (fichier['indexes'] as List).cast<Map>())
        '${i['collectionGroup']}:${[
          for (final f in (i['fields'] as List).cast<Map>())
            '${f['fieldPath']}-${f['order'] ?? f['arrayConfig']}',
        ].join(',')}',
    };
    for (final MapEntry(key: c, value: f) in formesListes.entries) {
      final tri = '${f.tri}-${f.recent ? 'DESCENDING' : 'ASCENDING'}';
      for (final champ in {...f.filtres, if (f.parCampus) 'campusId'}) {
        expect(presents, contains('$c:$champ-ASCENDING,$tri'));
      }
      if (f.cherchable) {
        expect(presents, contains('$c:recherche-CONTAINS,$tri'));
      }
    }
    expect(presents, contains('members:roles-CONTAINS,nom-ASCENDING'));
    expect(presents, contains('commentaires:masque-ASCENDING,le-DESCENDING'));
  });

  group('dossiers', () {
    late FakeFirebaseFirestore db;
    late DepotListes depot;
    setUp(() async {
      db = FakeFirebaseFirestore();
      depot = DepotListes(db, institutionId: 'a');
      for (var i = 0; i < 1005; i++) {
        await db.doc('institutions/a/frais/f${'$i'.padLeft(4, '0')}').set({
          // Trois dossiers partagent chaque date.
          'creeLe': Timestamp.fromMillisecondsSinceEpoch(1000 * (i ~/ 3)),
          'statut': i.isEven ? 'du' : 'solde',
          'solde': i.isEven ? 100 : 0,
          'campusId': i < 10 ? 'nord' : 'sud',
          'recherche': ['a', 'am', if (i == 777) 'amina'],
        });
      }
    });

    test('1 005 dossiers parcourus sans oubli ni doublon', () async {
      final r = RequeteListe('frais');
      final vus = <String>[];
      DocumentSnapshot? apres;
      var pages = 0;
      do {
        final p = await depot.page(r, apres: apres).first;
        expect(p.fiches.length, lessThanOrEqualTo(25));
        vus.addAll(p.fiches.map((f) => f.id));
        apres = p.suite;
        pages++;
      } while (apres != null);
      expect(pages, 41);
      expect(vus.length, 1005);
      expect(vus.toSet().length, 1005);
      expect(await depot.total(r), 1005);
      expect(await depot.somme(r, 'solde'), 503 * 100);
      expect((await depot.tout(r)).length, 1005);
    });

    test('filtre, recherche et campus', () async {
      expect(
          await depot.total(RequeteListe('frais', filtres: {'statut': 'du'})),
          503);
      final trouves =
          await depot.page(RequeteListe('frais', recherche: ' AMÍNA ')).first;
      expect(trouves.fiches.map((f) => f.id), ['f0777']);
      final limite = DepotListes(db, institutionId: 'a', campus: ['nord']);
      expect(await limite.total(RequeteListe('frais')), 10);
    });

    test('deux demandes identiques sont égales', () {
      RequeteListe r() => RequeteListe('members',
          filtres: {
            'statut': ['actif', 'suspendu'],
          },
          role: 'enseignant',
          recherche: 'Sara');
      expect(r(), r());
      expect(r().hashCode, r().hashCode);
      expect(r(), isNot(RequeteListe('members')));
    });
  });

  group('fil', () {
    late CollectionReference<Map<String, dynamic>> col;
    setUp(() => col = FakeFirebaseFirestore().collection('c'));

    Future<EtatFil> attendre(Stream<EtatFil> s, bool Function(EtatFil) quand) =>
        s.firstWhere(quand).timeout(const Duration(seconds: 5));

    test('305 messages, dates égales, ajout pendant la lecture', () async {
      for (var i = 0; i < 305; i++) {
        await col.doc('m${'$i'.padLeft(3, '0')}').set({
          // Une même seconde pour dix messages, à cheval sur deux tranches.
          'le': Timestamp.fromMillisecondsSinceEpoch(1000 * (i ~/ 10)),
        });
      }
      final fil = FilPagine(col);
      addTearDown(fil.fermer);
      final etats = fil.etats.asBroadcastStream();
      var e = await attendre(etats, (e) => e.elements.length == 50);
      expect(e.elements.last.id, 'm304');
      expect(e.encore, isTrue);

      final suite = attendre(etats, (e) => e.elements.length == 101);
      await col
          .doc('nouveau')
          .set({'le': Timestamp.fromMillisecondsSinceEpoch(999999)});
      await fil.precedents();
      e = await suite;
      expect(e.elements.last.id, 'nouveau');

      while (e.encore) {
        final n = e.elements.length;
        final prochain = attendre(etats, (e) => e.elements.length > n);
        await fil.precedents();
        e = await prochain;
      }
      expect(e.elements.map((f) => f.id), [
        for (var i = 0; i < 305; i++) 'm${'$i'.padLeft(3, '0')}',
        'nouveau',
      ]);
    });

    test('un fil court ou vide', () async {
      final fil = FilPagine(col);
      addTearDown(fil.fermer);
      final etats = fil.etats.asBroadcastStream();
      final vide = await attendre(etats, (_) => true);
      expect(vide.elements, isEmpty);
      expect(vide.encore, isFalse);
      final un = attendre(etats, (e) => e.elements.isNotEmpty);
      await col.add({'le': Timestamp.now()});
      expect((await un).elements.length, 1);
    });
  });
}
