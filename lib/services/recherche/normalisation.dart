import 'package:unorm_dart/unorm_dart.dart' as unorm;

final _formesDessinees = RegExp('[\ufb00-\ufb06\ufb50-\ufdff\ufe70-\ufefc]+');
final _invisibles =
    RegExp('[\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff\u00ad]');

/// Beaucoup de PDF arabes contiennent la forme dessinée des lettres (initiale,
/// médiane…) et des ligatures latines comme « \ufb01 ». Elles redeviennent les
/// lettres ordinaires, celles que l'on tape dans la recherche.
///
/// Le reste est intact : normaliser tout le texte changerait « n² » en « n2 ».
String texteDePdf(String brut) => brut
    .replaceAllMapped(_formesDessinees, (m) => unorm.nfkc(m[0]!))
    // Marques de sens et caractères invisibles laissés par la mise en page.
    .replaceAll(_invisibles, '');
