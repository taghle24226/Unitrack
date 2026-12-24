import '../core/l10n/langue.dart';
import 'calendrier_model.dart';
import 'user_model.dart';

/// Une promotion : une filière (« RSS ») à un niveau donné (« L2 »).
///
/// Le catalogue appartient à chaque établissement : le même code peut exister
/// dans deux universités sans qu'elles aient rien en commun.
class Promo {
  final String filiere;
  final String niveau;

  const Promo(this.filiere, this.niveau);

  /// « RSS - Réseau Système Sécurité » → « RSS ».
  static String codeFiliere(String filiere) =>
      filiere.split(' - ').first.trim();

  /// `null` si l'étudiant n'a pas encore renseigné sa filière et son niveau.
  static Promo? de(UserModel? user) {
    if (user == null || !user.estEtudiant) return null;
    final code = codeFiliere(user.filiere);
    if (code.isEmpty || user.niveau.isEmpty) return null;
    return Promo(code, user.niveau);
  }

  static Promo? depuisId(String id) {
    final parties = id.split('_');
    return parties.length == 2 ? Promo(parties[0], parties[1]) : null;
  }

  String get id => '${filiere}_$niveau';
  String get label => '$filiere - $niveau';

  @override
  bool operator ==(Object other) => other is Promo && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => label;
}

/// Semestres d'une année universitaire.
abstract final class Semestre {
  static const tous = ['S1', 'S2'];

  static String label(String code) => switch (code) {
        'S1' => t('Semestre 1'),
        'S2' => t('Semestre 2'),
        '' => t('Semestre non précisé'),
        _ => code,
      };

  /// « 2025-2026 », d'après le calendrier de l'établissement.
  static String anneeUniversitaire(DateTime date,
          [CalendrierUniversitaire c = const CalendrierUniversitaire()]) =>
      c.anneeUniversitaire(date);

  /// Année précédente : « 2025-2026 » → « 2024-2025 ».
  static String anneePrecedente(String annee) {
    final debut = int.parse(annee.split('-').first) - 1;
    return '$debut-${debut + 1}';
  }
}
