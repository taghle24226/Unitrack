import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uni_track/services/recherche/index_hybride.dart';
import 'package:uni_track/services/recherche/modele_e5_appareil.dart';

/// Téléchargement puis inférence réelle du modèle e5 sur un appareil, comparée
/// aux vecteurs calculés sur le Mac. Voir `tool/ia/servir_e5.sh`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const port = String.fromEnvironment('E5_PORT', defaultValue: '8099');
  final hote = defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';
  final source = 'http://$hote:$port/';

  testWidgets('installation, vecteurs de référence, suppression', (_) async {
    final client = HttpClient();
    final reponse =
        await (await client.getUrl(Uri.parse('${source}reference.json')))
            .close();
    final reference = (jsonDecode(await utf8.decodeStream(reponse)) as List)
        .cast<Map<String, dynamic>>();
    client.close();

    final dossier =
        Directory('${(await getTemporaryDirectory()).path}/essai_e5');
    final modele = ModeleE5(dossier: () async => dossier, source: source);
    addTearDown(modele.supprimer);
    await modele.supprimer();
    final chrono = Stopwatch()..start();
    expect(await modele.installer().last, 1);
    final installation = chrono.elapsedMilliseconds;
    chrono.reset();
    final avant = ProcessInfo.currentRss;
    final encodeur = await modele.ouvrir();
    final ouverture = chrono.elapsedMilliseconds;

    final temps = <int>[];
    var minimum = 1.0;
    for (final r in reference) {
      chrono.reset();
      final texte = r['texte'] as String;
      final v = r['question'] as bool
          ? await encodeur.question(texte)
          : await encodeur.passage(texte);
      temps.add(chrono.elapsedMicroseconds);
      final attendu = Float32List.fromList(
          [for (final x in r['vecteur'] as List) (x as num).toDouble()]);
      final c = cosinus(v, attendu);
      if (c < minimum) minimum = c;
    }
    final memoire = (ProcessInfo.currentRss - avant) ~/ 1000000;
    await encodeur.fermer();
    await modele.supprimer();
    expect(await modele.estInstalle(), isFalse);

    temps.sort();
    String ms(int us) => (us / 1000).toStringAsFixed(1);
    // Relevé par `docs/IA.md`.
    debugPrint('E5 ${defaultTargetPlatform.name} : ${temps.length} textes, '
        'cosinus minimum ${minimum.toStringAsFixed(4)}, '
        'médiane ${ms(temps[temps.length ~/ 2])} ms, '
        'p95 ${ms(temps[(temps.length * .95).floor()])} ms, '
        'ouverture $ouverture ms, installation $installation ms, '
        'mémoire +$memoire Mo');
    expect(minimum, greaterThan(0.99));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
