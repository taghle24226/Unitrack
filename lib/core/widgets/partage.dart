import 'dart:async';

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/pdf_service.dart';
import '../../services/tableur.dart';
import '../l10n/langue.dart';
import 'ui.dart';

/// Sur iPad, la feuille de partage s'ancre au bouton touché.
Rect? _origine(BuildContext bouton) {
  final boite = bouton.findRenderObject() as RenderBox?;
  return boite == null ? null : boite.localToGlobal(Offset.zero) & boite.size;
}

Future<void> _partager(BuildContext context, String nom, String type,
    Future<Uint8List> Function() contenu) async {
  final origine = _origine(context);
  try {
    final octets = await contenu();
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(octets, name: nom, mimeType: type)],
      fileNameOverrides: [nom],
      sharePositionOrigin: origine,
    ));
  } catch (_) {
    if (context.mounted) {
      afficherMessage(
          context, t('Le fichier n\'a pas pu être créé. Réessayez.'),
          erreur: true);
    }
  }
}

/// [logo] : lecture du logo de l'établissement émetteur, s'il en a un.
Future<void> partagerPiece(BuildContext context, PieceImprimee piece,
    {Future<Uint8List?>? logo}) {
  final nom = '${piece.titre}_${piece.numero}'
      .replaceAll(RegExp(r'[^\p{L}\p{N}_-]+', unicode: true), '_');
  return _partager(context, '$nom.pdf', 'application/pdf',
      () async => PdfService().genererPiece(piece, logo: await logo));
}

Future<void> partagerCsv(BuildContext context, String nom,
        List<String> colonnes, FutureOr<List<List<Object?>>> lignes) =>
    _partager(context, '$nom.csv', 'text/csv',
        () async => csv(colonnes, await lignes));

/// Télécharge une liste au format tableur. [lignes] peut lire les pages qui ne
/// sont pas encore affichées.
class BoutonExport extends StatelessWidget {
  final String nom;
  final List<String> colonnes;
  final FutureOr<List<List<Object?>>> Function() lignes;
  const BoutonExport(
      {super.key,
      required this.nom,
      required this.colonnes,
      required this.lignes});

  @override
  Widget build(BuildContext context) => Builder(
        builder: (bouton) => IconButton(
          tooltip: t('Exporter en CSV'),
          icon: const Icon(Icons.download_rounded),
          onPressed: () => partagerCsv(bouton, nom, colonnes, lignes()),
        ),
      );
}
