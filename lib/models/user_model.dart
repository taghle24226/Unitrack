import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { etudiant, enseignant, scolarite }

class UserModel {
  final String uid;
  final String email;
  final String nom;
  final String prenom;
  final UserRole role;
  final String filiere;
  final String niveau;
  final DateTime createdAt;
  final List<String> matieres;

  const UserModel({
    required this.uid,
    required this.email,
    required this.nom,
    required this.prenom,
    required this.role,
    required this.filiere,
    required this.niveau,
    required this.createdAt,
    this.matieres = const [],
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      nom: map['nom'] ?? '',
      prenom: map['prenom'] ?? '',
      role: UserRole.values.firstWhere(
        (r) => r.name == map['role'],
        orElse: () => UserRole.etudiant,
      ),
      filiere: map['filiere'] ?? '',
      niveau: map['niveau'] ?? '',
      createdAt: (map['createdAt'] as Timestamp).toDate(),
      matieres: List<String>.from(map['matieres'] ?? []),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'email': email,
        'nom': nom,
        'prenom': prenom,
        'role': role.name,
        'filiere': filiere,
        'niveau': niveau,
        'createdAt': Timestamp.fromDate(createdAt),
        'matieres': matieres,
      };
}
