import 'calendrier_model.dart';
import 'parse.dart';
import 'promo.dart';

/// Réglages d'un établissement. Aucun prix ni état de paiement ici : cette
/// fiche est lisible par tous ses membres.
class Etablissement {
  final String id, nom, sigle, ville, pays, langue, devise, code;

  /// « actif », « suspendu », « archive » ou « preparation ».
  final String etat;

  /// « complet », « lectureSeule » ou « aucun ».
  final String acces;
  final String inscriptionEtudiants;
  final Set<String> modules;
  final int? quotaEtudiants, quotaCampus;

  /// Gestion facultative des frais de scolarité, éteinte par défaut.
  final bool fraisActifs;

  /// Participe au réseau de vacations. Éteint tant qu'il ne l'a pas choisi.
  final bool recrutement;
  final bool demonstration;
  final CalendrierUniversitaire calendrier;

  const Etablissement({
    required this.id,
    required this.nom,
    this.sigle = '',
    this.ville = '',
    this.pays = '',
    this.langue = 'fr',
    this.devise = 'MRU',
    this.code = '',
    this.etat = 'actif',
    this.acces = 'complet',
    this.inscriptionEtudiants = 'validation',
    this.modules = const {},
    this.quotaEtudiants,
    this.quotaCampus,
    this.fraisActifs = false,
    this.recrutement = false,
    this.demonstration = false,
    this.calendrier = const CalendrierUniversitaire(),
  });

  bool get lectureSeule => acces == 'lectureSeule';
  bool get ferme => acces == 'aucun';
  String get court => sigle.isEmpty ? nom : sigle;

  factory Etablissement.fromMap(Map<String, dynamic> m, String id) {
    final quotas = m['quotas'] is Map ? m['quotas'] as Map : const {};
    return Etablissement(
      id: id,
      nom: m['nom']?.toString() ?? '',
      sigle: m['sigle']?.toString() ?? '',
      ville: m['ville']?.toString() ?? '',
      pays: m['pays']?.toString() ?? '',
      langue: m['langue']?.toString() ?? 'fr',
      devise: m['devise']?.toString() ?? 'MRU',
      code: m['code']?.toString() ?? '',
      etat: m['etat']?.toString() ?? '',
      acces: m['acces']?.toString() ?? 'aucun',
      inscriptionEtudiants:
          m['inscriptionEtudiants']?.toString() ?? 'validation',
      modules: lireTextes(m['modules']).toSet(),
      quotaEtudiants: lireInt(quotas['etudiants']),
      quotaCampus: lireInt(quotas['campus']),
      fraisActifs: m['fraisActifs'] == true,
      recrutement:
          m['recrutement'] is Map && (m['recrutement'] as Map)['actif'] == true,
      demonstration: m['demonstration'] == true,
      calendrier: CalendrierUniversitaire.fromMap(m['calendrier'] is Map
          ? Map<String, dynamic>.from(m['calendrier'] as Map)
          : const {}),
    );
  }
}

/// Filière ouverte par un établissement, avec ses niveaux.
class Filiere {
  final String code, nom, campusId, departementId;
  final List<String> niveaux;
  final bool active;
  const Filiere(this.code, this.nom, this.niveaux,
      {this.campusId = '', this.departementId = '', this.active = true});

  factory Filiere.fromMap(Map<String, dynamic> m, [String? id]) => Filiere(
        id ?? m['code']?.toString() ?? '',
        m['nom']?.toString() ?? '',
        lireTextes(m['niveaux']),
        campusId: m['campusId']?.toString() ?? '',
        departementId: m['departementId']?.toString() ?? '',
        active: m['active'] != false,
      );

  String get label => nom.isEmpty ? code : '$code - $nom';
  List<Promo> get promos => [for (final n in niveaux) Promo(code, n)];
}

/// Campus, faculté, département ou salle.
class Structure {
  final String id, type, nom, parentId;
  final int places;
  final bool active;
  const Structure(this.id, this.type, this.nom,
      {this.parentId = '', this.places = 0, this.active = true});

  factory Structure.fromMap(Map<String, dynamic> m, String id) => Structure(
        id,
        m['type']?.toString() ?? '',
        m['nom']?.toString() ?? '',
        parentId: m['parentId']?.toString() ?? '',
        places: lireInt(m['places']) ?? 0,
        active: m['active'] != false,
      );
}
