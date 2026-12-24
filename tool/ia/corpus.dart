import 'dart:convert';
import 'dart:io';

import 'package:uni_track/services/recherche/passage.dart';

class Question {
  final String texte, langue;

  /// Document et page qui répondent, `null` si le corpus n'a pas la réponse.
  final String? document;
  final int? page;
  final List<String> attendu;

  /// La question n'est pas dans la langue du document.
  final bool croisee;

  /// Écrite après le choix des seuils, pour les contrôler.
  final bool controle;

  /// Jeu de rejet : hors sujet, notion voisine absente du cours, ou question
  /// qui reprend les mots du cours sans que celui-ci y réponde.
  final String genre;
  Question(Map<String, dynamic> m)
      : texte = m['q'],
        langue = m['l'],
        document = m['doc'],
        page = m['page'],
        attendu = [...?(m['attendu'] as List?)?.cast<String>()],
        croisee = m['croisee'] ?? false,
        controle = m['lot'] == 'controle',
        genre = m['genre'] ?? '';
}

/// `ia` : réglage et contrôle. `rejet` : écrit ensuite, jamais utilisé pour
/// choisir un seuil.
List<Question> chargerQuestions([String jeu = 'ia']) => [
      for (final q in jsonDecode(
          File('test/donnees/questions_$jeu.json').readAsStringSync()) as List)
        Question(q as Map<String, dynamic>),
    ];

List<Passage> chargerCorpus() => [
      for (final d
          in (jsonDecode(File('test/donnees/corpus_ia.json').readAsStringSync())
              as Map)['documents'] as List)
        ...decouper(
          SourceTexte(
              id: d['id'],
              titre: d['titre'],
              matiereId: d['matiere'],
              matiere: '',
              type: TypeSource.ressource,
              route: '/',
              url: '${d['id']}.pdf'),
          (d['pages'] as List).cast<String>(),
          paginee: true,
        ),
    ];
