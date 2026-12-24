import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/providers/recherche_provider.dart';
import 'package:uni_track/services/recherche/encodeur.dart';
import 'package:uni_track/services/recherche/index_hybride.dart';
import 'package:uni_track/services/recherche/index_lexical.dart';
import 'package:uni_track/services/recherche/modele_e5_appareil.dart';
import 'package:uni_track/services/recherche/normalisation.dart';
import 'package:uni_track/services/recherche/passage.dart';
import 'package:uni_track/services/recherche/tokeniseur_e5.dart';

SourceTexte _source(String id, {String titre = 'Cours', String? url}) =>
    SourceTexte(
        id: id,
        titre: titre,
        matiereId: 'algo',
        matiere: 'Algorithmique',
        type: url == null ? TypeSource.cours : TypeSource.ressource,
        route: '/',
        url: url);

void main() {
  group('Découpage', () {
    test('page et section suivent le texte, sans jamais se chevaucher', () {
      final p = decouper(
          _source('pdf', url: 'x.pdf'),
          [
            'Introduction au cours.\n1. Les tris\nLe tri fusion divise le ta-\nbleau en deux.',
            'Suite du tri fusion.\n1.2 Tri rapide\nLe pivot sépare le tableau.',
            'الفصل الثالث الأشجار\nالشجرة الثنائية لها ابنان.',
          ],
          paginee: true);
      expect([
        for (final x in p) (x.page, x.section, x.texte)
      ], [
        (1, '', 'Introduction au cours.'),
        (1, '1. Les tris', 'Le tri fusion divise le tableau en deux.'),
        (2, '1. Les tris', 'Suite du tri fusion.'),
        (2, '1.2 Tri rapide', 'Le pivot sépare le tableau.'),
        (3, 'الفصل الثالث الأشجار', 'الشجرة الثنائية لها ابنان.'),
      ]);
    });

    test('un long texte est coupé en extraits lisibles, sans rien perdre', () {
      final phrases = [
        for (var i = 0; i < 80; i++) 'Phrase numéro $i du cours.'
      ];
      final texte = '${phrases.join(' ')} ${'sansponctuation ' * 120}';
      final p = decouper(_source('c'), [texte]);
      expect(p.every((x) => x.texte.length <= longueurPassage), isTrue);
      expect(p.every((x) => x.page == null), isTrue);
      expect(p.map((x) => x.texte).join(' ').replaceAll(RegExp(r'\s+'), ' '),
          texte.trim());
    });

    test('texte de PDF : lettres arabes et ligatures, exposants intacts', () {
      // « سلام » en formes dessinées, puis une ligature et un exposant.
      expect(texteDePdf('\ufeb3\ufefc\ufee1 de\ufb01ni en O(n²)\u200f'),
          'سلام de\u0066\u0069ni en O(n²)');
    });

    test('document scanné : aucune page n\'a de texte', () {
      expect(estScanne(['', ' \n 3 ']), isTrue);
      expect(estScanne(['', 'Une page de texte suffit.']), isFalse);
      expect(estScanne([]), isFalse);
    });
  });

  group('Recherche par mots', () {
    final index = IndexLexical([
      Passage(_source('tri', titre: 'Les tris'),
          'Le tri rapide a une complexité moyenne en O(n log n).'),
      Passage(_source('ip', titre: 'Adressage'),
          'Un masque de sous-réseau découpe une adresse IP.'),
      Passage(_source('ar', titre: 'الأشجار'),
          'الخوارزميّات تستعمل الشجرةَ الثنائية للبحث.'),
      Passage(_source('en', titre: 'Graphs'),
          'A shortest path is found with Dijkstra.'),
    ]);
    List<String> ids(String q) =>
        [for (final r in index.chercher(q)) r.passage.source.id];

    test('accents, casse, pluriel, élision et mots vides', () {
      expect(ids('COMPLEXITE des tris rapides').first, 'tri');
      expect(ids('sous-reseaux'), ['ip']);
      expect(ids('l\'adresse d\'un masque').first, 'ip');
      expect(ids('de la les'), isEmpty);
      expect(ids('photosynthèse'), isEmpty);
    });

    test('arabe : article, voyelles brèves et variantes de lettres', () {
      expect(ids('الشجره'), ['ar']);
      expect(ids('خوارزميات'), ['ar']);
    });

    test('la saisie en cours trouve déjà le début du mot', () {
      expect(ids('dijk'), ['en']);
    });

    test('mots mis en valeur dans l\'extrait', () {
      const texte = 'Les sous-réseaux IP.';
      expect([
        for (final (d, f) in Mots.positions(texte, 'réseau'))
          texte.substring(d, f)
      ], [
        'réseaux'
      ]);
    });

    test('index vide et question vide', () {
      expect(IndexLexical(const []).chercher('tri'), isEmpty);
      expect(index.chercher('  '), isEmpty);
    });
  });

  test('fusion : le sens complète les mots, sans rapport il se tait', () {
    final a = Passage(_source('a'), 'tri rapide'),
        b = Passage(_source('b'), 'quicksort');
    Float32List v(double x, double y) => Float32List.fromList([x, y]);
    final index =
        IndexHybride(IndexLexical([a, b]), {a: v(1, 0), b: v(0.98, 0.199)});
    expect([for (final r in index.chercher('tri', vecteur: v(1, 0))) r.passage],
        [a, b]);
    expect([for (final r in index.chercher('tri')) r.passage], [a]);
    expect(index.chercher('photosynthèse', vecteur: v(0, -1)), isEmpty);
  });

  test('moyenne des jetons non masqués, puis normalisation', () {
    final v = moyenneNormalisee([3, 0, 3, 8, 99, 99], [1, 1, 0], 2);
    expect(v[0], closeTo(0.6, 1e-6));
    expect(v[1], closeTo(0.8, 1e-6));
  });

  test('seuls les fichiers du stockage de l\'application sont lus', () {
    expect(
        estFichierUniTrack('institutions/uni-a/cours/prof/176_a.pdf'), isTrue);
    for (final url in [
      'https://exemple.com/institutions/uni-a/cours/prof/a.pdf',
      'https://firebasestorage.googleapis.com/v0/b/x/o/cours%2Fa.pdf?alt=media',
      'institutions/uni-a/cours/../../plateforme/a.pdf',
      'plateforme/justificatifs/f1/a.pdf',
      'http://firebasestorage.googleapis.com/v0/b/x/o/a.pdf',
      'https://firebasestorage.googleapis.com.pirate.net/v0/b/x/o/a.pdf',
      'http://127.0.0.1:9199/v0/b/x/o/a.pdf',
      'file:///etc/passwd',
    ]) {
      expect(estFichierUniTrack(url), isFalse, reason: url);
    }
  });

  group('Téléchargement du modèle', () {
    late HttpServer serveur;
    late Directory dossier;
    final contenu = utf8.encode('modele' * 5000);
    var envoye = contenu;
    FichierModele fichier({String? sha}) => (
          chemin: 'a/m.onnx',
          octets: contenu.length,
          sha256: sha ?? sha256.convert(contenu).toString()
        );
    setUp(() async {
      envoye = contenu;
      serveur = await HttpServer.bind('127.0.0.1', 0);
      serveur.listen((r) => r.response
        ..add(envoye)
        ..close());
      dossier = await Directory.systemTemp.createTemp('e5');
    });
    tearDown(() async {
      await serveur.close(force: true);
      await dossier.delete(recursive: true);
    });
    ModeleE5 modele({String? sha}) => ModeleE5(
        dossier: () async => dossier,
        source: 'http://127.0.0.1:${serveur.port}/',
        fichiers: [fichier(sha: sha)]);

    test('installé si l\'empreinte est exacte, puis supprimé', () async {
      final m = modele();
      expect(await m.estInstalle(), isFalse);
      expect(await m.installer().last, 1);
      expect(await m.estInstalle(), isTrue);
      await m.supprimer();
      expect(await m.estInstalle(), isFalse);
    });

    test('empreinte fausse, fichier tronqué ou trop long : rien ne reste',
        () async {
      await expectLater(
          modele(sha: 'autre').installer().last, throwsFormatException);
      for (final faux in [
        contenu.sublist(10),
        [...contenu, 1]
      ]) {
        envoye = Uint8List.fromList(faux);
        await expectLater(modele().installer().last, throwsFormatException);
      }
      expect(await modele().estInstalle(), isFalse);
      expect(dossier.listSync(recursive: true).whereType<File>().toList(),
          isEmpty);
    });
  });

  // Les fichiers officiels pèsent trop lourd pour le dépôt. `E5_DOSSIER` indique
  // où `tool/ia/telecharger.sh` les a placés.
  final officiel = Platform.environment['E5_DOSSIER'];
  test('jetons identiques à la bibliothèque de référence', () {
    final jetons = TokeniseurE5(
        File('$officiel/sentencepiece.bpe.model').readAsBytesSync());
    final reference =
        jsonDecode(File('test/donnees/jetons_e5.json').readAsStringSync())
            as List;
    for (final [String texte, List ids] in reference.cast<List>()) {
      expect(jetons.encoder(texte), ids, reason: texte);
    }
  }, skip: officiel == null ? 'E5_DOSSIER absent' : false);
}
