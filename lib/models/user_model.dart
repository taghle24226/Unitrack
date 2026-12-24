import 'droits.dart';
import 'parse.dart';

/// Espace de l'application. Les métiers de l'administration (direction,
/// scolarité, finances…) partagent le même, où chacun ne voit que ce que ses
/// droits ouvrent.
enum UserRole { etudiant, enseignant, scolarite }

/// Une personne dans UN établissement. La même personne a autant de fiches que
/// d'établissements, sans lien entre leurs droits.
class UserModel {
  final String uid;
  final String email;
  final String nom;
  final String prenom;

  /// Espace ouvert.
  final UserRole role;

  /// Établissement ouvert, vide tant qu'aucun n'est choisi.
  final String institutionId;
  final String filiere;
  final String niveau;
  final DateTime createdAt;

  /// Rôles dans l'établissement : « direction », « enseignant »…
  final Set<String> roles;

  /// Droits issus des rôles et des délégations.
  final Set<String> droits;

  /// Promotion et classes dont les contenus sont lisibles.
  final List<String> cibles;
  final List<String> classes;

  /// Campus couverts par une délégation. Vide : tout l'établissement.
  final List<String> campus;
  final String campusId, groupe, matricule;

  /// « actif », « enAttente », « suspendu », « refuse » ou « parti ».
  final String statut;
  final bool emailVerifie;

  /// Droits sur la console du propriétaire.
  final Set<String> plateforme;

  const UserModel({
    required this.uid,
    required this.email,
    required this.nom,
    required this.prenom,
    required this.role,
    required this.filiere,
    required this.niveau,
    required this.createdAt,
    this.institutionId = '',
    this.roles = const {},
    this.droits = const {},
    this.cibles = const [],
    this.classes = const [],
    this.campus = const [],
    this.campusId = '',
    this.groupe = '',
    this.matricule = '',
    this.statut = 'actif',
    this.emailVerifie = false,
    this.plateforme = const {},
  });

  String get nomComplet => '$prenom $nom'.trim();
  bool get compteValide => statut == 'actif';
  bool get estEtudiant => roles.contains('etudiant');
  bool get estEnseignant => roles.contains('enseignant');

  bool peut(String droit) => droits.contains(droit);
  bool peutUn(Iterable<String> liste) => liste.any(droits.contains);

  /// Espaces ouverts par [roles], l'administration d'abord.
  static List<UserRole> espacesDe(Iterable<String> roles) => [
        if (roles.any((r) => r != 'etudiant' && r != 'enseignant'))
          UserRole.scolarite,
        if (roles.contains('enseignant')) UserRole.enseignant,
        if (roles.contains('etudiant')) UserRole.etudiant,
      ];

  /// Fiche de membre, écrite uniquement par le serveur.
  factory UserModel.fromMap(Map<String, dynamic> map,
      {String? uid, String institutionId = '', UserRole? espace}) {
    final roles = lireTextes(map['roles']).toSet();
    return UserModel(
      uid: uid ?? map['uid'] ?? '',
      email: map['email'] ?? '',
      nom: map['nom'] ?? '',
      prenom: map['prenom'] ?? '',
      role: espace ?? espacesDe(roles).firstOrNull ?? UserRole.etudiant,
      institutionId: institutionId,
      filiere: map['filiere'] ?? '',
      niveau: map['niveau'] ?? '',
      createdAt: lireDate(map['createdAt']) ?? dateInconnue,
      roles: roles,
      droits: Droits.de(roles, lireTextes(map['droits'])),
      cibles: lireTextes(map['cibles']),
      classes: lireTextes(map['classes']),
      campus: lireTextes(map['campus']),
      campusId: map['campusId'] ?? '',
      groupe: map['groupe'] ?? '',
      matricule: map['matricule'] ?? '',
      statut: map['statut'] ?? 'enAttente',
      emailVerifie: map['emailVerifie'] == true,
    );
  }

  UserModel avecPlateforme(Set<String> permissions) => UserModel(
        uid: uid,
        email: email,
        nom: nom,
        prenom: prenom,
        role: role,
        institutionId: institutionId,
        filiere: filiere,
        niveau: niveau,
        createdAt: createdAt,
        roles: roles,
        droits: droits,
        cibles: cibles,
        classes: classes,
        campus: campus,
        campusId: campusId,
        groupe: groupe,
        matricule: matricule,
        statut: statut,
        emailVerifie: emailVerifie,
        plateforme: permissions,
      );
}

/// Un établissement auquel la personne appartient, ou a demandé l'accès.
class Appartenance {
  final UserModel membre;

  /// Nom au moment de l'arrivée, pour l'afficher même si l'espace est fermé.
  final String etablissement;
  final DateTime? du, au;
  const Appartenance(this.membre, this.etablissement, {this.du, this.au});

  String get institutionId => membre.institutionId;

  factory Appartenance.fromMap(Map<String, dynamic> m, String institutionId) =>
      Appartenance(
        UserModel.fromMap(m, institutionId: institutionId),
        m['etablissement']?.toString() ?? '',
        du: lireDate(m['accesDu']),
        au: lireDate(m['accesAu']),
      );

  bool active(DateTime maintenant) =>
      membre.statut == 'actif' &&
      membre.roles.isNotEmpty &&
      (du == null || !maintenant.isBefore(du!)) &&
      (au == null || maintenant.isBefore(au!));
}
