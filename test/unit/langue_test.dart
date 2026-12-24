import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/l10n/langue.dart';
import 'package:uni_track/core/l10n/traductions_ar.dart';
import 'package:uni_track/core/l10n/traductions_en.dart';
import 'package:uni_track/core/utils/dates.dart';

/// Un ou plusieurs littéraux accolés, comme les accepte Dart.
const _litteral = r"((?:'(?:[^'\\]|\\.)*'\s*)+)";

String _valeur(String source) => RegExp(r"'((?:[^'\\]|\\.)*)'")
    .allMatches(source)
    .map((m) => m[1]!)
    .join()
    .replaceAll(r"\'", "'")
    .replaceAll(r'\n', '\n');

/// Textes passés à `t` et `tn` dans tout le code.
Set<String> _cles() {
  final cles = <String>{};
  for (final f in Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))) {
    final source = f
        .readAsStringSync()
        .replaceAll(RegExp('^\\s*//.*', multiLine: true), '');
    for (final m in RegExp('\\bt\\(\\s*$_litteral').allMatches(source)) {
      cles.add(_valeur(m[1]!));
    }
    for (final m in RegExp('\\btn\\([^\']*?,\\s*$_litteral,\\s*$_litteral')
        .allMatches(source)) {
      cles.addAll([_valeur(m[1]!), _valeur(m[2]!)]);
    }
  }
  return cles;
}

/// Textes enregistrés en français dans la base et traduits à l'affichage.
const _enregistres = [
  'Admis', 'Rattrapage', 'Ajourné', //
  'Très Bien', 'Bien', 'Assez Bien', 'Passable', 'Insuffisant',
  'TD', 'TP', 'Examen', 'Cours', 'Cours magistral', 'Rendu',
];

void main() {
  tearDown(() => Langue.courante = 'fr');
  final cles = {..._cles(), ..._enregistres};

  test('le code contient bien des textes à traduire', () {
    expect(cles.length, greaterThan(500));
  });

  for (final (nom, dictionnaire) in [
    ('anglais', traductionsEn),
    ('arabe', traductionsAr),
  ]) {
    test('aucun texte ne manque en $nom', () {
      expect(cles.difference(dictionnaire.keys.toSet()), isEmpty);
    });

    test('les variables sont conservées en $nom', () {
      Set<String?> variables(String s) =>
          RegExp(r'\{\w+\}').allMatches(s).map((m) => m[0]).toSet();
      for (final e in dictionnaire.entries) {
        expect(variables(e.value), variables(e.key), reason: e.key);
      }
    });
  }

  test('aucune traduction arabe ne reste en français', () {
    const latins = {'Email', 'PDF'};
    for (final e in traductionsAr.entries) {
      if (latins.contains(e.key)) continue;
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(e.value), isTrue,
          reason: e.key);
    }
  });

  test('accord en nombre : zéro est singulier en français, pas en anglais', () {
    expect(tn(0, '{n} matière', '{n} matières'), '0 matière');
    Langue.courante = 'en';
    expect(tn(0, '{n} matière', '{n} matières'), '0 subjects');
    expect(tn(1, '{n} matière', '{n} matières'), '1 subject');
  });

  test('un nom latin est isolé dans une phrase arabe', () {
    Langue.courante = 'ar';
    expect(t('Bonjour, {prenom}', {'prenom': 'Sara'}),
        'صباح الخير، \u2068Sara\u2069');
  });

  test('dates et délais dans les trois langues', () {
    final d = DateTime(2026, 1, 5, 8, 30);
    expect(dateLongue(d), 'Lundi 5 janv.');
    expect(dansCombien(d, DateTime(2026, 1, 5, 8)), 'dans 31 min');
    Langue.courante = 'en';
    expect(dateLongue(d), 'Monday 5 Jan');
    expect(dansCombien(d, DateTime(2026, 1, 4, 8)), 'tomorrow at 08:30');
    Langue.courante = 'ar';
    expect(dateLongue(d), 'الإثنين 5 جانفي');
  });
}
