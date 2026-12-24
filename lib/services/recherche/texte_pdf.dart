import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import 'normalisation.dart';

/// Texte d'un document, page par page. Remplacé dans les tests.
typedef ExtracteurTexte = Future<List<String>> Function(Uint8List octets);

/// Pages au-delà desquelles un document n'est plus lu en entier.
const pagesMax = 400;

Future<List<String>> extraireTextePdf(Uint8List octets) async {
  await pdfrxFlutterInitialize();
  final document = await PdfDocument.openData(octets);
  try {
    final pages = <String>[];
    for (final page in document.pages.take(pagesMax)) {
      pages.add(texteDePdf((await page.loadText())?.fullText ?? ''));
    }
    return pages;
  } finally {
    await document.dispose();
  }
}
