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
}
