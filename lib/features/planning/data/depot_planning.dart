import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/depot.dart';
import '../../../models/edt_model.dart';
import '../../../models/fiche.dart';
import '../../../models/promo.dart';
import '../../../models/seance.dart';

/// Emplois du temps et examens.
mixin DepotPlanning on Depot {
  // ── Emploi du temps ────────────────────────────────────────────────────────

  Stream<EdtModel?> edt(Promo promo) =>
      col('edt').doc(promo.id).snapshots().map(
            (d) => d.data() == null ? null : EdtModel.fromMap(d.data()!, d.id),
          );

  Stream<List<EdtModel>> tousLesEdt() =>
      liste(col('edt').where('estActuelle', isEqualTo: true), EdtModel.fromMap);

  Future<void> publierEdt(Promo promo, Semaine semaine) {
    final maintenant = DateTime.now();
    return col('edt').doc(promo.id).set({
      'filiere': promo.filiere,
      'niveau': promo.niveau,
      'semaineDu': Timestamp.fromDate(SemaineType.lundiDe(maintenant)),
      'version': FieldValue.increment(1),
      'estActuelle': true,
      'creneaux': SemaineType.versCreneaux(semaine),
      'publieAt': Timestamp.fromDate(maintenant),
    }, SetOptions(merge: true));
  }

  /// Examens à partir de [depuis]. [promoId] : ceux qu'un étudiant peut lire.
  Stream<List<Fiche>> examens({required DateTime depuis, String promoId = ''}) {
    Query<Map<String, dynamic>> q = col('examens');
    if (promoId.isNotEmpty) {
      q = q
          .where('visible', isEqualTo: true)
          .where('promoId', isEqualTo: promoId);
    }
    return liste(
        q
            .where('debut', isGreaterThanOrEqualTo: Timestamp.fromDate(depuis))
            .orderBy('debut'),
        (m, id) => Fiche(id, m));
  }
}
