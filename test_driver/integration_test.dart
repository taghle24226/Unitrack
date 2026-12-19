import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Enregistre les captures dans le dossier `CAPTURES`.
Future<void> main() => integrationDriver(
      onScreenshot: (nom, octets, [args]) async {
        final dossier = Platform.environment['CAPTURES'] ?? 'build/captures';
        final fichier = File('$dossier/$nom.png');
        await fichier.create(recursive: true);
        await fichier.writeAsBytes(octets);
        return true;
      },
      // Flutter annonce « All tests passed » même si aucun test n'a démarré.
      responseDataCallback: (donnees) {
        if (donnees?['parcoursTermine'] != true) {
          stderr.writeln('ÉCHEC : le parcours ne s\'est pas exécuté.');
          exit(2);
        }
        stdout.writeln('Parcours exécuté jusqu\'au bout.');
      },
    );
