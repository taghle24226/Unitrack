import '../core/data/depot.dart';
import '../core/data/depot_fichiers.dart';
import '../features/classes/data/depot_classes.dart';
import '../features/classes/data/depot_devoirs.dart';
import '../features/etablissements/data/depot_etablissement.dart';
import '../features/evaluation/data/depot_evaluation.dart';
import '../features/messagerie/data/depot_messagerie.dart';
import '../features/planning/data/depot_planning.dart';

export '../core/data/depot.dart' show Ecriture, ecrire;

/// Tous les dépôts de l'établissement ouvert. Façade gardée pour les écrans
/// existants ; un nouvel écran demande le dépôt de son domaine.
class UniTrackRepository extends Depot
    with
        DepotEtablissement,
        DepotDevoirs,
        DepotClasses,
        DepotEvaluation,
        DepotPlanning,
        DepotMessagerie,
        DepotFichiers {
  UniTrackRepository(super.db, super.storage,
      {required super.institutionId, super.cibles, super.campus});
}
