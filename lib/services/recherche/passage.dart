/// Nature d'un contenu consultable, telle qu'elle est présentée.
enum TypeSource { cours, devoir, ressource }

/// Contenu auquel l'utilisateur a accès : un cours, un devoir ou un fichier
/// joint à l'un des deux.
class SourceTexte {
  final String id, titre, matiereId, matiere;
  final TypeSource type;

  /// Écran d'origine dans l'application.
  final String route;

  /// Fichier joint, `null` pour un texte saisi dans l'application.
  final String? url;

  const SourceTexte({
    required this.id,
    required this.titre,
    required this.matiereId,
    required this.matiere,
    required this.type,
    required this.route,
    this.url,
  });
}

/// Extrait d'une source, avec de quoi le retrouver et le vérifier.
class Passage {
  final SourceTexte source;

  /// Page du document, à partir de 1. `null` hors document paginé.
  final int? page;
  final String section;
  final String texte;

  const Passage(this.source, this.texte, {this.page, this.section = ''});

  /// Texte donné aux moteurs : le titre et la section situent l'extrait.
  String get contexte =>
      [source.titre, if (section.isNotEmpty) section, texte].join('. ');

  String get reference => '${source.id}#${page ?? 0}#${texte.hashCode}';
}

final _titre = RegExp(
    r'^(?:(?:chapitre|chapter|section|partie|part|annexe|appendix|الفصل|القسم|الباب|المبحث)(?![\p{L}])|(?:\d+(?:\.\d+)*|[IVX]+)[.)]?\s+\p{L})',
    unicode: true,
    caseSensitive: false);
final _finPhrase = RegExp(r'(?<=[.!?؟;:])\s+');
final _lettre = RegExp(r'\p{L}', unicode: true);

/// Longueur visée d'un extrait : assez pour répondre, assez court pour être lu
/// et cité.
const longueurPassage = 700;

bool _estTitre(String ligne) =>
    ligne.length <= 90 &&
    _titre.hasMatch(ligne) &&
    !RegExp(r'[.;,:]$').hasMatch(ligne);

/// Découpe les [pages] d'une source. Un extrait ne chevauche jamais deux pages
/// ni deux sections : la page citée est toujours la bonne.
List<Passage> decouper(SourceTexte source, List<String> pages,
    {bool paginee = false}) {
  final passages = <Passage>[];
  var section = '';
  for (final (i, page) in pages.indexed) {
    final corps = StringBuffer();
    void vider() {
      for (final bloc in _blocs(corps.toString())) {
        passages.add(Passage(source, bloc,
            page: paginee ? i + 1 : null, section: section));
      }
      corps.clear();
    }

    for (final brute in page.split(RegExp(r'\r\n|\r|\n'))) {
      final ligne = brute.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (ligne.isEmpty) continue;
      if (_estTitre(ligne)) {
        vider();
        section = ligne;
      } else {
        // Mot coupé en fin de ligne.
        final texte = corps.toString();
        if (texte.endsWith('-') &&
            RegExp(r'^\p{Ll}', unicode: true).hasMatch(ligne)) {
          corps
            ..clear()
            ..write(texte.substring(0, texte.length - 1));
        } else if (texte.isNotEmpty) {
          corps.write(' ');
        }
        corps.write(ligne);
      }
    }
    vider();
  }
  return passages;
}

Iterable<String> _blocs(String texte) sync* {
  if (_lettre.allMatches(texte).length < 3) return;
  var bloc = '';
  for (var phrase in texte.split(_finPhrase)) {
    // Une phrase sans fin (tableau, code) est coupée au mot.
    while (phrase.length > longueurPassage) {
      final coupe = phrase.lastIndexOf(' ', longueurPassage);
      final fin = coupe > longueurPassage ~/ 2 ? coupe : longueurPassage;
      if (bloc.isNotEmpty) yield bloc;
      bloc = '';
      yield phrase.substring(0, fin).trim();
      phrase = phrase.substring(fin).trim();
    }
    if (bloc.isNotEmpty && bloc.length + phrase.length >= longueurPassage) {
      yield bloc;
      bloc = '';
    }
    bloc = bloc.isEmpty ? phrase : '$bloc $phrase';
  }
  if (bloc.trim().isNotEmpty) yield bloc.trim();
}

/// Un PDF dont aucune page ne contient de texte est une suite d'images.
bool estScanne(List<String> pages) =>
    pages.isNotEmpty && pages.every((p) => _lettre.allMatches(p).length < 10);
