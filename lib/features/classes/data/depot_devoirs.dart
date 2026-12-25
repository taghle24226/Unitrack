import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/depot.dart';
import '../../../models/devoir_model.dart';
import '../../../models/fiche.dart';
import '../../../models/parse.dart';
import '../../../models/rendu_model.dart';

/// Devoirs, rendus et corrections.
mixin DepotDevoirs on Depot {
  // ── Devoirs et rendus ──────────────────────────────────────────────────────

  /// Devoirs de la promotion et des classes rejointes.
  Stream<List<DevoirModel>> mesDevoirs() => pourMoi(() =>
      liste(col('devoirs').where('cible', whereIn: cibles), DevoirModel.fromMap)
          .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline))));

  Stream<List<DevoirModel>> devoirsEnseignant(String uid) => liste(
          col('devoirs').where('enseignantId', isEqualTo: uid),
          DevoirModel.fromMap)
      .map((l) => l..sort((a, b) => a.deadline.compareTo(b.deadline)));

  Future<void> creerDevoir(DevoirModel devoir) =>
      col('devoirs').add(devoir.toMap());

  /// Suit aussi les métadonnées : un rendu passe de « en attente » à « reçu »
  /// quand le serveur le confirme.
  Stream<List<RenduModel>> _rendus(Query<Map<String, dynamic>> q) =>
      q.snapshots(includeMetadataChanges: true).map((s) => [
            for (final d in s.docs)
              RenduModel.fromMap(d.data(), d.id,
                  enAttente: d.metadata.hasPendingWrites),
          ]);

  Stream<List<RenduModel>> rendusEtudiant(String uid) =>
      _rendus(col('rendus').where('etudiantId', isEqualTo: uid));

  Stream<List<RenduModel>> rendusEnseignant(String uid) =>
      _rendus(col('rendus').where('enseignantId', isEqualTo: uid)).map((l) => l
        ..sort((a, b) => (b.rendusAt ?? dateInconnue)
            .compareTo(a.rendusAt ?? dateInconnue)));

  /// L'identifiant est déterministe : un double envoi ne crée pas de doublon.
  static String idRendu(String devoirId, String uid) => '${devoirId}_$uid';

  /// L'heure de réception est fixée par le serveur, y compris quand le rendu
  /// part plus tard, au retour du réseau. [RenduModel.deposeLocalAt] garde
  /// l'heure de l'appareil à titre indicatif.
  ///
  /// La version remplacée est copiée dans l'historique avec le même envoi.
  Future<void> soumettreRendu(RenduModel rendu, {RenduModel? remplace}) {
    final ref = col('rendus').doc(idRendu(rendu.devoirId, rendu.etudiantId));
    final lot = db.batch();
    if (remplace != null) _versionner(lot, ref, remplace);
    lot.set(ref, {
      ...rendu.toMap(),
      'rendusAt': FieldValue.serverTimestamp(),
      'horodatage': 'serveur',
    });
    return lot.commit();
  }

  /// Copie fidèle, numérotée par les heures de réception et de correction : un
  /// même dépôt retourné deux fois donne deux copies. Une version encore en
  /// attente du réseau n'a pas d'heure : elle n'a jamais été reçue.
  static void _versionner(WriteBatch lot,
      DocumentReference<Map<String, dynamic>> ref, RenduModel r) {
    final recu = r.rendusAt;
    if (recu == null || r.enAttente) return;
    final id = '${recu.microsecondsSinceEpoch}'
        '_${r.corrigeAt?.microsecondsSinceEpoch ?? 0}';
    lot.set(ref.collection('versions').doc(id), {
      if (r.texte != null) 'texte': r.texte,
      if (r.fichier != null) 'fichier': r.fichier,
      if (r.note != null) 'note': r.note,
      if (r.feedback != null) 'feedback': r.feedback,
      'statut': r.statut.name,
      'rendusAt': Timestamp.fromDate(recu),
    });
  }

  Stream<List<Fiche>> versionsRendu(String id) =>
      liste(col('rendus').doc(id).collection('versions'), (m, v) => Fiche(v, m))
          .map((l) => l..sort((a, b) => b.id.compareTo(a.id)));

  // ── Correction ─────────────────────────────────────────────────────────────

  DocumentReference<Map<String, dynamic>> _brouillon(String id) =>
      col('rendus').doc(id).collection('prive').doc('brouillon');

  /// Brouillon de correction, lu par l'enseignant seulement.
  Future<Fiche?> brouillon(String id) async {
    final d = await _brouillon(id).get();
    return d.data() == null ? null : Fiche(d.id, d.data()!);
  }

  Future<void> garderBrouillon(String id, Map<String, Object?> valeurs) =>
      _brouillon(id).set({...valeurs, 'le': FieldValue.serverTimestamp()});

  /// Rend le travail à l'étudiant, sans note, pour une nouvelle version.
  Future<void> retournerRendu(RenduModel rendu, String feedback) {
    final ref = col('rendus').doc(rendu.id);
    final lot = db.batch();
    _versionner(lot, ref, rendu);
    lot.update(ref, {
      'note': FieldValue.delete(),
      'criteres': FieldValue.delete(),
      'feedback': feedback,
      'statut': StatutRendu.aReprendre.name,
      'corrigeAt': FieldValue.serverTimestamp(),
    });
    return lot.commit();
  }

  Future<void> corrigerRendu(String id, double note, String feedback,
          {List<double> criteres = const []}) =>
      col('rendus').doc(id).update({
        'note': note,
        'feedback': feedback,
        if (criteres.isNotEmpty) 'criteres': criteres,
        'statut': StatutRendu.corrige.name,
        'corrigeAt': FieldValue.serverTimestamp(),
      });
}
