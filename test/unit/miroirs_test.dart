import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/features/plateforme/clients_screen.dart'
    show libelleOperation;
import 'package:uni_track/core/utils/montants.dart';
import 'package:uni_track/features/scolarite/dossiers/frais_screen.dart';
import 'package:uni_track/models/droits.dart';
import 'package:uni_track/services/backend.dart';
import 'package:uni_track/services/refus_backend.dart';
import 'package:uni_track/services/tableur.dart';

/// Ce que l'application recopie du serveur doit lui rester identique.
void main() {
  test('droits : même table que le serveur', () {
    final serveur =
        jsonDecode(File('functions/src/droits.json').readAsStringSync()) as Map;
    expect(Droits.parRole.keys.toSet(), serveur.keys.toSet());
    for (final MapEntry(:key, :value) in serveur.entries) {
      expect(Droits.parRole[key], (value as List).toSet(), reason: key);
    }
  });

  test('devises : mêmes décimales que le serveur', () {
    final source =
        File('functions/src/facturation/argent.ts').readAsStringSync();
    final table =
        RegExp(r'DECIMALES[^{]*\{([^}]*)\}').firstMatch(source)!.group(1)!;
    expect(decimalesDevise, {
      for (final m in RegExp(r'([A-Z]{3}): (\d)').allMatches(table))
        m[1]!: int.parse(m[2]!),
    });
  });

  test('chaque refus du serveur a son message', () {
    final cles = {
      for (final f in Directory('functions/src')
          .listSync(recursive: true)
          .whereType<File>())
        for (final m
            in RegExp(r"refus\('([a-z-]+)'").allMatches(f.readAsStringSync()))
          m[1]!,
    };
    expect(cles.length, greaterThan(50));
    for (final cle in cles) {
      expect(messageRefus(RefusBackend(cle, 'BRUT')), isNot('BRUT'),
          reason: cle);
    }
  });

  // Un appel mal nommé ou un champ mal orthographié se voit ici, pas à l'écran.
  test('chaque appel de l\'application respecte un contrat', () {
    final contrats =
        jsonDecode(File('test/donnees/contrats.json').readAsStringSync())
            as Map<String, dynamic>;
    var appels = 0, champsVus = 0;
    final fautes = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final source = f.readAsStringSync();
      for (final m in RegExp(
              r"(?:action:\s*|appeler\(\s*|appelerServeur\(\s*\w+,\s*\w+,\s*)'([a-z]+(?:\.[a-zA-Z]+)+)'(?:,\s*(?:donnees:\s*)?(?:const )?\{)?")
          .allMatches(source)) {
        appels++;
        final contrat = contrats[m[1]] as Map?;
        if (contrat == null) {
          fautes.add('${f.path} : ${m[1]} inconnue');
          continue;
        }
        if (!m[0]!.endsWith('{')) continue;
        for (final champ in _clesDirectes(source, m.end)) {
          champsVus++;
          if (champ != 'institutionId' &&
              !(contrat['entree'] as Map).containsKey(champ)) {
            fautes.add('${f.path} : ${m[1]}.$champ');
          }
        }
      }
    }
    expect(fautes, isEmpty);
    expect(appels, greaterThan(70));
    expect(champsVus, greaterThan(45));
  });

  test('chaque permission d\'un contrat existe', () {
    final contrats =
        jsonDecode(File('test/donnees/contrats.json').readAsStringSync())
            as Map<String, dynamic>;
    final connus = Droits.parRole.values.expand((d) => d).toSet();
    for (final MapEntry(:key, :value) in contrats.entries) {
      final acces = '${(value as Map)['acces']}';
      if (!acces.startsWith('établissement : ') ||
          acces.endsWith('tout membre actif')) {
        continue;
      }
      expect(connus, containsAll(acces.split(' : ')[1].split(' ou ')),
          reason: key);
    }
  });

  group('montants', () {
    test('lecture et écriture sans virgule flottante', () {
      expect(lireMontant('12 345,50', 'MRU'), 1234550);
      expect(lireMontant('0,1', 'MRU'), 10);
      expect(lireMontant('1000', 'XOF'), 1000);
      expect(lireMontant('1,5', 'XOF'), isNull);
      expect(lireMontant('1,234', 'MRU'), isNull);
      expect(lireMontant('-5', 'MRU'), isNull);
      expect(lireMontant('abc', 'MRU'), isNull);
      for (final n in [0, 1, 99, 100, 1234550, 999999999]) {
        expect(lireMontant(montantSaisie(n, 'MRU'), 'MRU'), n);
      }
    });
    test('un échéancier retombe toujours sur le total', () {
      final e = echeancier(100000, 3, DateTime(2026, 1, 31));
      expect(e.fold(0, (s, x) => s + x.montant), 100000);
      expect([
        for (final x in e) x.date
      ], [
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 31)
      ]);
    });
  });

  group('tableur', () {
    test('une formule saisie par quelqu\'un ne s\'exécute pas', () {
      final t = utf8.decode(csv([
        'Nom'
      ], [
        ['=1+1'], ['@x'], [-3], ['a;b"c'], //
      ]));
      expect(t, contains("'=1+1"));
      expect(t, contains("'@x"));
      expect(t, contains('\n-3\r'));
      expect(t, contains('"a;b""c"'));
    });
    test('lit les séparateurs usuels, les guillemets et les lignes vides', () {
      for (final s in [';', ',', '\t']) {
        final (titres, lignes) =
            lireCsv('\uFEFFNom${s}Email\r\n"Ould${s}A"${s}a@b.c\r\n\r\n');
        expect(titres, ['nom', 'email']);
        expect(lignes, [
          ['Ould${s}A', 'a@b.c'],
        ]);
      }
      expect(lireCsv(''), (const <String>[], const <List<String>>[]));
    });
  });

  test('chaque opération du journal a un libellé', () {
    final cles = <String>{};
    for (final f in Directory('functions/src')
        .listSync(recursive: true)
        .whereType<File>()) {
      if (!f.path.endsWith('.ts')) continue;
      final source = f.readAsStringSync();
      for (final m in RegExp(
              r"journal(?:iser|Local)\([a-z]+, ctx, (?:[a-z]+ \? )?((?:'[^']+'(?: : )?)+|`[^`]+`)")
          .allMatches(source)) {
        final texte = m[1]!;
        if (texte.startsWith('`')) {
          final famille = texte.substring(1, texte.indexOf('.'));
          cles.addAll(switch (famille) {
            'classe' => ['ajouter', 'accepter', 'refuser', 'exclure', 'groupe'],
            'structure' => ['campus', 'faculte', 'departement', 'salle'],
            'membre' => ['actif', 'suspendu', 'refuse'],
            'contrat' => ['grace', 'expire', 'actif'],
            'etablissement' => ['actif', 'suspendu', 'archive'],
            'etudiant' => ['reinscription', 'redoublement', 'transfert'],
            'candidature' => ['admise', 'refusee', 'complement'],
            'frais' => ['bourse', 'remise'],
            _ => ['?'],
          }
              .map((v) => '$famille.$v'));
        } else {
          cles.addAll(RegExp(r"'([^']+)'").allMatches(texte).map((x) => x[1]!));
        }
      }
    }
    expect(cles.length, greaterThan(60));
    expect([
      for (final c in [...cles, 'proprietaire.initialisation'])
        if (libelleOperation(c) == c) c,
    ], isEmpty);
  });

  // Sans ce schéma d'URL, Firebase arrête l'application iOS au moment
  // d'envoyer le code du second facteur.
  test('iOS : schéma de retour du second facteur déclaré', () {
    final id = RegExp(r"appId: '(1:\d+:ios:\w+)'")
        .firstMatch(File('lib/firebase_options.dart').readAsStringSync())![1]!;
    expect(File('ios/Runner/Info.plist').readAsStringSync(),
        contains('<string>app-${id.replaceAll(':', '-')}</string>'));
  });
}

/// Clés d'un littéral `{…}` ouvert juste avant [debut], sans ses sous-objets.
List<String> _clesDirectes(String source, int debut) {
  final cles = <String>[];
  var niveau = 1;
  for (var i = debut; i < source.length && niveau > 0; i++) {
    final c = source[i];
    if (c == '{' || c == '(' || c == '[') niveau++;
    if (c == '}' || c == ')' || c == ']') niveau--;
    if (c == "'") {
      final fin = RegExp(r"(?:[^'\\]|\\.)*'").matchAsPrefix(source, i + 1);
      if (fin == null) break;
      // Une clé suit « { », « , » ou « ) » ; « ? 'a' : 'b' » n'en est pas une.
      if (niveau == 1 &&
          source.startsWith(RegExp(r'\s*:'), fin.end) &&
          RegExp(r'[{,)]\s*(?://.*\s*)*$')
              .hasMatch(source.substring(max(0, i - 200), i))) {
        cles.add(source.substring(i + 1, fin.end - 1));
      }
      i = fin.end - 1;
    }
  }
  return cles;
}
