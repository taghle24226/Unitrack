import '../core/l10n/langue.dart';
import 'user_model.dart';

/// Une promotion : une filière (« RSS ») à un niveau donné (« L2 »).
class Promo {
  final String filiere;
  final String niveau;

  const Promo(this.filiere, this.niveau);

  static const filieresLicence = [
    'RSS - Réseau Système Sécurité',
    'DSI - Développement Système Informatique',
    'DWM - Développement Web Multimédia',
  ];

  static const filieresMaster = [
    'CB - Cybersécurité',
    'IA - Intelligence Artificielle',
  ];

  static const niveauxLicence = ['L1', 'L2', 'L3'];
  static const niveauxMaster = ['M1', 'M2'];
  static const niveaux = [...niveauxLicence, ...niveauxMaster];

  static List<String> filieresPour(String niveau) =>
      niveauxMaster.contains(niveau) ? filieresMaster : filieresLicence;

  /// Toutes les promotions ouvertes à l'inscription.
  static final List<Promo> toutes = [
    for (final n in niveaux)
      for (final f in filieresPour(n)) Promo(codeFiliere(f), n),
  ];

  /// « RSS - Réseau Système Sécurité » → « RSS ».
  static String codeFiliere(String filiere) =>
      filiere.split(' - ').first.trim();

  /// `null` si l'étudiant n'a pas encore renseigné sa filière et son niveau.
  static Promo? de(UserModel? user) {
    if (user == null || user.role != UserRole.etudiant) return null;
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

  /// L'année universitaire commence en septembre : « 2025-2026 ».
  static String anneeUniversitaire(DateTime date) {
    final debut = date.month >= 9 ? date.year : date.year - 1;
    return '$debut-${debut + 1}';
  }

  /// Année précédente : « 2025-2026 » → « 2024-2025 ».
  static String anneePrecedente(String annee) {
    final debut = int.parse(annee.split('-').first) - 1;
    return '$debut-${debut + 1}';
  }

  /// Semestre en cours d'après le calendrier : S1 de septembre à janvier, S2
  /// de février à août. Sert uniquement à choisir l'onglet affiché en premier.
  static String enCours(DateTime date) =>
      date.month >= 9 || date.month == 1 ? 'S1' : 'S2';
}
