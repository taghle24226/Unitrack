import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/l10n/langue.dart';
import 'package:uni_track/features/scolarite/resultats/publier_resultats_screen.dart';
import 'package:uni_track/models/promo.dart';
import 'package:uni_track/models/publication_model.dart';
import 'package:uni_track/models/resultat_model.dart';
import 'package:uni_track/models/user_model.dart';
import 'package:uni_track/services/pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ResultatModel resultat(int matieres, {String nom = 'Matière'}) =>
      ResultatModel(
        id: 'r',
        etudiantId: 'e',
        semestre: 'S1',
        anneeUniv: '2026-2027',
        moyenneGenerale: 9.997,
        mention: 'Insuffisant',
        statut: 'Ajourné',
        publie: true,
        verrouille: true,
        publieAt: DateTime(2026, 12, 20),
        credits: 22,
        version: 2,
        seuilMatiere: 8.5,
        seuilSemestre: 10,
        lignes: [
          for (var i = 0; i < matieres; i++)
            {
              'matiere': '$nom ${i + 1}',
              'coefficient': 2,
              'credits': 4,
              'td': 12.5,
              'tp': i.isEven ? 14 : null,
              'exam': 9,
              'moyenne': 11.25,
              'absences': i % 3,
              'incomplete': i.isOdd,
            },
        ],
      );

  UserModel etudiant(String prenom, String nom) => UserModel.fromMap({
        'prenom': prenom,
        'nom': nom,
        'role': 'etudiant',
        'filiere': 'RSS - Réseau Système Sécurité',
        'niveau': 'L2',
        'uid': 'e',
      });

  // Nombre de pages lu dans la structure du document.
  int pages(Uint8List pdf) => RegExp(r'/Type\s*/Page(?![s\w])')
      .allMatches(String.fromCharCodes(pdf))
      .length;

  test('mots arabes, latins et nombres dans l\'ordre de lecture', () {
    expect(PdfService.suites('السداسي 1 · 2026-2027', true), [
      ('السداسي', true),
      ('1', false),
      ('·', false),
      ('2026-2027', false),
    ]);
    // Une suite latine garde son sens au milieu de l'arabe.
    expect(PdfService.suites('مدخل إلى SQL Server 2 متقدم', true), [
      ('مدخل', true),
      ('إلى', true),
      ('SQL Server 2', false),
      ('متقدم', true),
    ]);
    expect(PdfService.suites('النسخة 2، مصححة', true),
        [('النسخة', true), ('،2', false), ('مصححة', true)]);
    // Document français : le nom arabe reste d'un seul tenant.
    expect(PdfService.suites('عبد الرحمن Benali · S1', false), [
      ('عبد الرحمن', true),
      ('Benali', false),
      ('·', false),
      ('S1', false),
    ]);
  });

  // `BULLETINS=dossier flutter test …` garde les PDF pour les regarder.
  final sortie = Platform.environment['BULLETINS'];

  for (final (nom, langue, user, r, attendu) in [
    ('simple', 'fr', etudiant('Sara', 'Benali'), resultat(6), 1),
    (
      'long',
      'fr',
      etudiant('Marie-Anastasia Wilhelmina',
          'Ould-Abdessalam de la Bretonnière-Constantinopolitaine'),
      resultat(60,
          nom: 'Architecture avancée des systèmes distribués et tolérance '
              'aux pannes'),
      6
    ),
    (
      'arabe',
      'ar',
      etudiant('سارة', 'بن علي'),
      resultat(30, nom: 'مدخل إلى قواعد البيانات SQL'),
      3
    ),
    (
      'mixte',
      'fr',
      etudiant('عبد الرحمن', 'Benali'),
      resultat(4, nom: 'الرياضيات'),
      1
    ),
  ]) {
    test('bulletin $nom : $attendu page(s), tous les caractères présents',
        () async {
      Langue.courante = langue;
      addTearDown(() => Langue.courante = 'fr');
      final manquants = <String>[];
      // La bibliothèque écrit un message pour chaque caractère sans glyphe.
      final pdf = await runZoned(
          () => PdfService().genererBulletin(user: user, resultat: r),
          zoneSpecification: ZoneSpecification(
              print: (_, __, ___, ligne) => manquants.add(ligne)));
      if (sortie != null) File('$sortie/$nom.pdf').writeAsBytesSync(pdf);
      expect(manquants, isEmpty);
      expect(pages(pdf), attendu);
    });
  }

  test('procès-verbal : figé, trié, sans étudiant perdu', () async {
    final piece = pieceProcesVerbal(
      cle: (
        promo: Promo.depuisId('RSS_L2')!,
        semestre: 'S1',
        annee: '2026-2027'
      ),
      version: VersionPublication.fromMap(
          {'etat': 'finale', 'auteurNom': 'Claire Dubois', 'total': 2}, '2'),
      resultats: [
        ResultatModel.fromMap(
            {'etudiantId': 'z', 'moyenneGenerale': 9, 'statut': 'Ajourné'},
            'z'),
        ResultatModel.fromMap({
          'etudiantId': 'e',
          'moyenneGenerale': 14.5,
          'statut': 'Admis',
          'credits': 30
        }, 'e'),
      ],
      etudiants: {'e': etudiant('Sara', 'Benali')},
      etablissement: 'Université des Dunes',
    );
    expect([for (final l in piece.lignes) l.first],
        ['Ancien étudiant', 'Sara Benali']);
    expect(piece.totaux.first.$2, '1');
    final logo = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
    expect(pages(await PdfService().genererPiece(piece, logo: logo)), 1);
    expect(
        pages(await PdfService().genererBulletin(
            user: etudiant('Sara', 'Benali'),
            resultat: resultat(4),
            etablissement: 'جامعة الكثبان',
            logo: logo)),
        1);
  });
}
