import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les règles d'organisation du code, vérifiées plutôt que rappelées.
void main() {
  Iterable<File> couche(String nom) => Directory('lib/features')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.contains('/$nom/') && f.path.endsWith('.dart'));
  Iterable<String> imports(File f) =>
      RegExp(r"^import '([^']+)'", multiLine: true)
          .allMatches(f.readAsStringSync())
          .map((m) => m[1]!);

  test('domain : ni Firebase, ni écran, ni provider', () {
    expect(couche('domain'), isNotEmpty);
    expect([
      for (final f in couche('domain'))
        for (final i in imports(f))
          if (RegExp(r'^package:(cloud_|firebase|flutter/(material|widgets)|flutter_riverpod)')
                  .hasMatch(i) ||
              RegExp(r'(presentation|application|data)/').hasMatch(i))
            '${f.path} : $i',
    ], isEmpty);
  });

  test('presentation : jamais Firestore directement', () {
    expect([
      for (final f in couche('presentation'))
        for (final i in imports(f))
          if (i.startsWith('package:cloud_') || i.contains('/data/'))
            '${f.path} : $i',
    ], isEmpty);
  });

  test('data : aucun écran', () {
    expect([
      for (final f in couche('data'))
        for (final i in imports(f))
          if (i.contains('presentation/') || i.contains('widgets/'))
            '${f.path} : $i',
    ], isEmpty);
  });
}
