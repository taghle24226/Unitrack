/// Évalue l'assistant sur le jeu de démonstration, avec ou sans modèle.
///
/// Usage : dart run tool/ia/evaluer_assistant.dart [--service http://127.0.0.1:8090]
///   [--vecteurs v.json] [--jeu rejet] [--details]
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:uni_track/services/assistant/assistant.dart';
import 'package:uni_track/services/assistant/redacteur.dart';
import 'package:uni_track/services/recherche/index_hybride.dart';
import 'package:uni_track/services/recherche/index_lexical.dart';
import 'package:uni_track/services/recherche/passage.dart';

import 'corpus.dart';
import 'observe.dart';

String _net(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

Future<void> main(List<String> args) async {
  String? option(String nom) {
    final i = args.indexOf(nom);
    return i < 0 ? null : args[i + 1];
  }

  final passages = chargerCorpus();
  final questions = chargerQuestions(option('--jeu') ?? 'ia');
  Map? vecteurs;
  if (option('--vecteurs') case final f?) {
    vecteurs = jsonDecode(File(f).readAsStringSync()) as Map;
  }
  Float32List vecteur(String jeu, int i) => Float32List.fromList(
      [for (final x in vecteurs![jeu][i] as List) (x as num).toDouble()]);
  final index = IndexHybride(IndexLexical(passages), {
    if (vecteurs != null)
      for (final (i, p) in passages.indexed) p: vecteur('passages', i),
  });
  final service = option('--service');
  final modele = service == null ? null : Observe(ServiceLocal(service));
  if (modele != null && !await modele.disponible()) {
    stderr.writeln('Service injoignable : $service');
    exit(1);
  }
  final assistant = Assistant(modele);

  var avecReponse = 0, bonnes = 0, trouvees = 0, bonnePage = 0;
  var sans = 0, refus = 0, citations = 0, citationsExactes = 0, repli = 0;
  var brutes = 0, brutesExactes = 0;
  final temps = <int>[];
  final parGenre = <String, (int, int)>{};
  for (final (i, q) in questions.indexed) {
    final resultats = index.chercher(q.texte,
        vecteur: vecteurs == null ? null : vecteur('questions', i));
    modele?.derniere = null;
    final chrono = Stopwatch()..start();
    final r = await assistant.repondre(q.texte, resultats);
    temps.add(chrono.elapsedMilliseconds);
    for (final c in r.citations) {
      citations++;
      if (_net(c.passage.texte).contains(_net(c.extrait))) citationsExactes++;
    }
    for (final c in modele?.derniere?['citations'] as List? ?? const []) {
      brutes++;
      if (passages.any(
          (Passage p) => _net(p.texte).contains(_net('${c['extrait']}')))) {
        brutesExactes++;
      }
    }
    if (modele?.derniere != null && !r.redigee) repli++;
    final String verdict;
    if (q.document == null) {
      sans++;
      if (!r.trouvee) refus++;
      verdict = r.trouvee ? 'INVENTÉ' : 'refus correct';
    } else {
      avecReponse++;
      final texte = [r.texte ?? '', for (final c in r.citations) c.extrait]
          .join(' ')
          .toLowerCase();
      final page = r.citations.any(
          (c) => c.passage.source.id == q.document && c.passage.page == q.page);
      final juste =
          r.trouvee && q.attendu.any((a) => texte.contains(a.toLowerCase()));
      if (r.trouvee) trouvees++;
      if (page) bonnePage++;
      if (juste && page) bonnes++;
      verdict = juste && page
          ? 'juste'
          : r.trouvee
              ? 'FAUX ou autre page'
              : 'non trouvé';
    }
    final (ok, n) = parGenre['${q.genre} ${q.langue}'] ?? (0, 0);
    parGenre['${q.genre} ${q.langue}'] = (
      ok + (verdict == 'juste' || verdict == 'refus correct' ? 1 : 0),
      n + 1
    );
    if (args.contains('--details')) {
      print('$verdict | ${q.texte} | ${r.texte ?? '—'}'
          '${r.redigee ? '' : ' [recopié]'}');
    }
  }
  temps.sort();
  String pc(int a, int b) =>
      b == 0 ? '-' : '$a/$b (${(100 * a / b).round()} %)';
  print('\nModèle : ${service ?? 'aucun'} ; recherche : '
      '${vecteurs == null ? 'mots' : 'hybride'}');
  print('Réponse attendue et bonne page citée : ${pc(bonnes, avecReponse)}');
  print('Une réponse est donnée : ${pc(trouvees, avecReponse)}, '
      'bonne page citée : ${pc(bonnePage, avecReponse)}');
  print('Questions sans réponse refusées : ${pc(refus, sans)}');
  for (final genre in {for (final q in questions) q.genre}) {
    for (final l in genre.isEmpty ? const [] : const ['fr', 'ar', 'en']) {
      final (ok, n) = parGenre['$genre $l'] ?? (0, 0);
      print('  $genre $l : ${pc(ok, n)}');
    }
  }
  print('Citations affichées exactes : ${pc(citationsExactes, citations)}');
  if (modele != null) {
    print('Citations du modèle exactes avant vérification : '
        '${pc(brutesExactes, brutes)}, réponses écartées : $repli');
  }
  print('Durée : médiane ${temps[temps.length ~/ 2]} ms, '
      'p95 ${temps[(temps.length * .95).floor()]} ms');
}
