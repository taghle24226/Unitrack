import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_10y.dart' as tz;
import 'package:uni_track/features/recrutement/domain/disciplines.dart';
import 'package:uni_track/features/recrutement/domain/reseau.dart';
import 'package:uni_track/features/settings/aide.dart';
import 'package:uni_track/models/fiche.dart';

void main() {
  setUpAll(tz.initializeTimeZones);

  test('disciplines : même référentiel que le serveur', () {
    final serveur = (jsonDecode(
            File('functions/src/recrutement/disciplines.json')
                .readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    expect([
      for (final d in disciplines) [d.id, d.fr, d.en, d.ar, d.synonymes]
    ], [
      for (final d in serveur)
        [d['id'], d['fr'], d['en'], d['ar'], d['synonymes']]
    ]);
    expect({for (final d in disciplines) d.id}, hasLength(disciplines.length));
  });

  test('une discipline se trouve en trois langues et sans accent', () {
    List<String> trouver(String s) => [
          for (final d in disciplines)
            if (d.correspond(s)) d.id,
        ];
    for (final s in ['reseaux', 'Réseaux', 'routing', 'شبكات', 'cisco']) {
      expect(trouver(s), contains('info.reseaux'), reason: s);
    }
    expect(trouver('zzz'), isEmpty);
  });

  test('séances d\'une mission : mêmes dates que le serveur', () {
    final v = jsonDecode(File('test/donnees/missions.json').readAsStringSync());
    for (final m in (v['missions'] as List).cast<Map<String, dynamic>>()) {
      expect([
        for (final s in seancesDe(Fiche('', m)))
          [
            s.cle,
            s.debut.toUtc().toIso8601String(),
            s.fin.toUtc().toIso8601String(),
          ],
      ], m['seances'], reason: m['nom'] as String);
      expect(m['seances'], isNotEmpty);
    }
  });

  test('chaque avis du serveur a son texte', () {
    final source =
        File('functions/src/recrutement/modele.ts').readAsStringSync();
    final types = RegExp(r"'([a-z-]+)'")
        .allMatches(RegExp(r'export type TypeAvis =([^;]+);')
            .firstMatch(source)!
            .group(1)!)
        .map((m) => m[1]!)
        .toList();
    expect(types.length, greaterThan(15));
    final defaut = texteAvis(const Fiche('', {'type': '?'})).$1;
    for (final type in types) {
      expect(texteAvis(Fiche('', {'type': type})).$1, isNot(defaut),
          reason: type);
    }
  });

  test('la version annoncée est celle du paquet', () {
    final pub = File('pubspec.yaml').readAsStringSync();
    expect(RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(pub)![1],
        versionApplication);
  });
}
