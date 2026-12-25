import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/data/depot.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/matiere_model.dart';
import '../../../models/module_model.dart';
import '../../../models/promo.dart';
import '../../../models/user_model.dart';

/// Formations, structures, personnes et programme.
mixin DepotEtablissement on Depot {
  // ── Établissement ──────────────────────────────────────────────────────────

  Stream<List<Filiere>> filieres() => liste(col('filieres'), Filiere.fromMap)
      .map((l) => l..sort((a, b) => a.code.compareTo(b.code)));

  Stream<List<Structure>> structures() =>
      liste(col('structures'), Structure.fromMap)
          .map((l) => l..sort((a, b) => a.nom.compareTo(b.nom)));

  // ── Utilisateurs ───────────────────────────────────────────────────────────

  UserModel _membre(Map<String, dynamic> m, String id) =>
      UserModel.fromMap(m, uid: id, institutionId: institutionId);

  static List<UserModel> _presents(List<UserModel> l) => _parNom([
        for (final u in l)
          if (const {'actif', 'enAttente', 'suspendu'}.contains(u.statut)) u,
      ]);

  Stream<List<UserModel>> etudiantsDe(Promo promo) => liste(
        dansCampus(col('members')
            .where('roles', arrayContains: 'etudiant')
            .where('promoId', isEqualTo: promo.id)),
        _membre,
      ).map((l) => _presents(l).where((u) => u.compteValide).toList());

  Stream<List<UserModel>> personnel() => liste(
        dansCampus(col('members').where('roles', arrayContainsAny: const [
          'enseignant',
          'scolarite',
          'administrateur',
          'direction',
          'pedagogie',
          'finances',
          'recruteur',
        ])),
        _membre,
      ).map(_presents);

  static List<UserModel> _parNom(List<UserModel> l) => l
    ..sort((a, b) => '${a.nom} ${a.prenom}'
        .toLowerCase()
        .compareTo('${b.nom} ${b.prenom}'.toLowerCase()));

  // ── Modules et matières ────────────────────────────────────────────────────

  Stream<List<ModuleModel>> modules(Promo promo) => liste(
        col('modules')
            .where('filiere', isEqualTo: promo.filiere)
            .where('niveau', isEqualTo: promo.niveau),
        ModuleModel.fromMap,
      ).map((l) => l..sort((a, b) => a.nom.compareTo(b.nom)));

  Stream<List<MatiereModel>> matieresDe(Promo promo) =>
      _matieres(col('matieres').where('promoId', isEqualTo: promo.id));

  Stream<List<MatiereModel>> matieresEnseignant(String uid) =>
      _matieres(col('matieres').where('enseignantId', isEqualTo: uid));

  Stream<List<MatiereModel>> toutesLesMatieres() => _matieres(col('matieres'));

  Stream<List<MatiereModel>> _matieres(Query<Map<String, dynamic>> q) =>
      liste(q, MatiereModel.fromMap).map((l) =>
          l.where((m) => m.estActive).toList()
            ..sort((a, b) => a.nom.compareTo(b.nom)));

  Future<void> enregistrerModule(ModuleModel module) => module.id.isEmpty
      ? col('modules').add(module.toMap())
      : col('modules')
          .doc(module.id)
          .set(module.toMap(), SetOptions(merge: true));

  Future<void> enregistrerMatiere(MatiereModel matiere) => matiere.id.isEmpty
      ? col('matieres').add(matiere.toMap())
      : col('matieres')
          .doc(matiere.id)
          .set(matiere.toMap(), SetOptions(merge: true));
}
