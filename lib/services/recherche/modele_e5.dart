/// Modèle e5-small exécuté sur l'appareil (Android, iOS). Le navigateur garde
/// la recherche par mots.
library;

export 'modele_e5_absent.dart' if (dart.library.io) 'modele_e5_appareil.dart';
