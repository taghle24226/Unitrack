import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/services/assistant/assistant.dart';
import 'package:uni_track/services/recherche/index_lexical.dart';

import '../../tool/ia/corpus.dart';

/// Garde-fou : la qualité mesurée sans modèle (docs/IA.md) ne doit pas baisser.
void main() {
  final passages = chargerCorpus();
  final questions = chargerQuestions();
  final index = IndexLexical(passages);

  test('57 questions : bon passage dans les trois premiers', () {
    final avec = questions.where((q) => q.document != null);
    final bonnes = avec.where((q) => index.chercher(q.texte).take(3).any(
        (r) => r.passage.source.id == q.document && r.passage.page == q.page));
    expect((questions.length, avec.length), (57, 45));
    expect(bonnes.length, greaterThanOrEqualTo(37));
  });

  test('assistant : citations exactes, aucune réponse inventée', () async {
    for (final q in questions) {
      final r =
          await Assistant(null).repondre(q.texte, index.chercher(q.texte));
      for (final c in r.citations) {
        expect(c.passage.texte.replaceAll(RegExp(r'\s+'), ' '),
            contains(c.extrait.replaceAll(RegExp(r'\s+'), ' ')));
      }
      if (q.document == null) expect(r.trouvee, isFalse, reason: q.texte);
    }
  });

  test('jeu de rejet : hors sujet refusé, aucune bonne question rejetée',
      () async {
    final compte = <String, int>{};
    final questions = chargerQuestions('rejet');
    for (final q in questions) {
      final r =
          await Assistant(null).repondre(q.texte, index.chercher(q.texte));
      final page = r.citations.any(
          (c) => c.passage.source.id == q.document && c.passage.page == q.page);
      if (q.document == null ? !r.trouvee : page) {
        compte.update(q.genre, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    expect(questions.length, 54);
    expect(compte['horsSujet'], 12);
    expect(compte['reponse'], 18);
    // Niveau mesuré, pas un objectif : voir docs/IA.md.
    expect(compte['voisin']! + compte['piege']!, greaterThanOrEqualTo(16));
  });
}
