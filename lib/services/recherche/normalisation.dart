import 'package:unorm_dart/unorm_dart.dart' as unorm;

/// Beaucoup de PDF arabes contiennent la forme dessinée des lettres (initiale,
/// médiane…) et des ligatures latines comme « ﬁ ». NFKC redonne les lettres
/// ordinaires, celles que l'on tape dans la recherche.
String texteDePdf(String brut) => unorm
    .nfkc(brut)
    // Marques de sens et caractères invisibles laissés par la mise en page.
    .replaceAll(
        RegExp('[\u200b-\u200f\u202a-\u202e\u2066-\u2069\ufeff\u00ad]'), '');
