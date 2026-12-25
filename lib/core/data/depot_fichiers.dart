import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show Uint8List;

import 'depot.dart';

/// Envoi des pièces jointes.
mixin DepotFichiers on Depot {
  static const tailleMaxFichier = 20 * 1024 * 1024;

  // ── Fichiers ───────────────────────────────────────────────────────────────

  /// Envoie un fichier dans l'espace de [uid] et renvoie son chemin. Il n'a pas
  /// d'adresse publique : le serveur remet un lien court à qui y a droit.
  Future<String> envoyerFichier({
    required String dossier,
    required String uid,
    required Uint8List octets,
    required String nom,
    String salleId = '',
  }) async {
    if (institutionId.isEmpty) throw StateError('Aucun établissement ouvert');
    final nomSur = nom.replaceAll(RegExp(r'[^\w.\-À-ÿ ]'), '_');
    final chemin = 'institutions/$institutionId/$dossier/$uid/'
        '${salleId.isEmpty ? '' : '$salleId~'}'
        '${DateTime.now().millisecondsSinceEpoch}_$nomSur';
    await storage()
        .ref(chemin)
        .putData(octets, SettableMetadata(contentType: typeMime(nom)))
        .timeout(const Duration(minutes: 2));
    return chemin;
  }

  /// Type du fichier d'après son extension : le navigateur l'utilise pour
  /// afficher un PDF ou une image au lieu de les télécharger.
  static String? typeMime(String nom) =>
      switch (nom.split('.').last.toLowerCase()) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'gif' => 'image/gif',
        'webp' => 'image/webp',
        'txt' => 'text/plain',
        'zip' => 'application/zip',
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        _ => null,
      };

  /// Nom d'origine, d'après le chemin renvoyé par [envoyerFichier] ou une
  /// ancienne adresse.
  static String nomFichier(String url) {
    final segments = Uri.tryParse(url)?.pathSegments ?? const [];
    if (segments.isEmpty) return 'Fichier';
    final nom = segments.last.split('/').last;
    return nom.replaceFirst(RegExp(r'^(?:[^~]*~)?\d{10,}_'), '');
  }
}
