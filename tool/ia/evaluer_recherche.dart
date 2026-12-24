/// Compare la recherche par mots et la recherche hybride sur le jeu de
/// démonstration. Lancé par `tool/ia/evaluer.sh`.
///
/// `--jetons f` écrit les jetons des passages et des questions, calculés par le
/// code de l'application. `--vecteurs f` relit les vecteurs du modèle officiel.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:uni_track/services/recherche/encodeur.dart';
import 'package:uni_track/services/recherche/index_hybride.dart';
import 'package:uni_track/services/recherche/index_lexical.dart';
import 'package:uni_track/services/recherche/tokeniseur_e5.dart';

import 'corpus.dart';

void main(List<String> args) {
  final passages = chargerCorpus();
  String? option(String nom) {
    final i = args.indexOf(nom);
    return i < 0 ? null : args[i + 1];
  }

  final questions = chargerQuestions(option('--jeu') ?? 'ia');

  if (option('--jetons') case final sortie?) {
    final jetons = TokeniseurE5(File(option('--modele')!).readAsBytesSync());
    File(sortie).writeAsStringSync(jsonEncode({
      'passages': [
        for (final p in passages) jetons.encoder(E5Small.passage(p.contexte)),
      ],
      'questions': [
        for (final q in questions) jetons.encoder(E5Small.question(q.texte)),
      ],
    }));
    if (option('--textes') case final f?) {
      File(f).writeAsStringSync(jsonEncode({
        'passages': [for (final p in passages) p.contexte],
        'questions': [for (final q in questions) q.texte],
      }));
    }
    return;
  }

  Map<String, List<Float32List>>? vecteurs;
  if (option('--vecteurs') case final f?) {
    vecteurs = (jsonDecode(File(f).readAsStringSync()) as Map).map((k, v) =>
        MapEntry(k as String, [
          for (final l in v as List)
            Float32List.fromList([for (final x in l as List) (x as num) + 0.0]),
        ]));
  }
  final lexical = IndexLexical(passages);
  final hybride = IndexHybride(lexical, {
    if (vecteurs != null)
      for (final (i, p) in passages.indexed) p: vecteurs['passages']![i],
  });

  final lignes = <String, List<(Question, int?, int)>>{};
  for (final mode in ['mots', if (vecteurs != null) 'hybride']) {
    for (final (i, q) in questions.indexed) {
      final r = hybride.chercher(q.texte,
          vecteur: mode == 'mots' ? null : vecteurs!['questions']![i]);
      final rang = r.indexWhere(
          (x) => x.passage.source.id == q.document && x.passage.page == q.page);
      (lignes[mode] ??= []).add((q, rang < 0 ? null : rang + 1, r.length));
    }
  }
  String pc(int a, int b) =>
      b == 0 ? '-' : '$a/$b (${(100 * a / b).round()} %)';
  print('${passages.length} passages, ${questions.length} questions\n');
  print('| Mode | Groupe | Bon passage en tête | Dans les 3 premiers | MRR |');
  print('|---|---|---|---|---|');
  for (final MapEntry(key: mode, value: l) in lignes.entries) {
    for (final (nom, garde) in <(String, bool Function(Question))>[
      ('toutes', (q) => true),
      ('français', (q) => q.langue == 'fr'),
      ('arabe', (q) => q.langue == 'ar'),
      ('anglais', (q) => q.langue == 'en'),
      ('même langue', (q) => !q.croisee),
      ('autre langue', (q) => q.croisee),
      ('jeu de réglage', (q) => !q.controle),
      ('jeu de contrôle', (q) => q.controle),
    ]) {
      final g = [
        for (final x in l)
          if (x.$1.document != null && garde(x.$1)) x
      ];
      final mrr =
          g.fold(0.0, (s, x) => s + (x.$2 == null ? 0 : 1 / x.$2!)) / g.length;
      print(
          '| $mode | $nom | ${pc(g.where((x) => x.$2 == 1).length, g.length)} '
          '| ${pc(g.where((x) => (x.$2 ?? 99) <= 3).length, g.length)} '
          '| ${mrr.toStringAsFixed(2)} |');
    }
    final sans = [
      for (final x in l)
        if (x.$1.document == null) x
    ];
    print('| $mode | sans réponse : aucun résultat '
        '| ${pc(sans.where((x) => x.$3 == 0).length, sans.length)} | | |');
    for (final genre in {for (final x in sans) x.$1.genre}) {
      if (genre.isEmpty) continue;
      final g = [
        for (final x in sans)
          if (x.$1.genre == genre) x
      ];
      print('| $mode | — $genre : aucun résultat '
          '| ${pc(g.where((x) => x.$3 == 0).length, g.length)} | | |');
    }
    if (args.contains('--details')) {
      for (final (q, rang, n) in l) {
        if (rang != 1)
          print('<!-- $mode : ${q.texte} → rang $rang, $n résultats -->');
      }
    }
  }
}
