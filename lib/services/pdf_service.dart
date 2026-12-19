import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../core/utils/dates.dart';
import '../models/promo.dart';
import '../models/resultat_model.dart';
import '../models/user_model.dart';

class PdfService {
  /// Contenu du bulletin officiel. Les polices sont embarquées : les polices
  /// PDF standard ne couvrent pas tous les noms.
  Future<Uint8List> genererBulletin({
    required UserModel user,
    required ResultatModel resultat,
  }) async {
    final notes = resultat.lignes;
    final moyenne = resultat.moyenneGenerale;
    final admis = resultat.statut == 'Admis';
    final pdf = pw.Document(
      title: 'Bulletin ${user.nomComplet}',
      theme: pw.ThemeData.withFont(
        base: pw.Font.ttf(
            await rootBundle.load('assets/fonts/Roboto-Regular.ttf')),
        bold:
            pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
      ),
    );

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (ctx) => [
        // En-tête
        pw.Container(
          color: const PdfColor.fromInt(0xFF4F6EF7),
          padding: const pw.EdgeInsets.all(20),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'BULLETIN DE RÉSULTATS',
                style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '${resultat.anneeUniv} — ${Semestre.label(resultat.semestre)}',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 13),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 20),
        // Infos étudiant
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '${user.prenom} ${user.nom}',
                  style: pw.TextStyle(
                      fontSize: 14, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text('${user.filiere} — ${user.niveau}'),
                pw.Text(
                    'Publié le ${dateCourte(resultat.publieAt ?? DateTime.now())}'),
              ],
            ),
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: pw.BoxDecoration(
                color: admis
                    ? const PdfColor.fromInt(0xFFE0FAF1)
                    : const PdfColor.fromInt(0xFFFFECEE),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                resultat.statut.toUpperCase(),
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: admis
                      ? const PdfColor.fromInt(0xFF00C07F)
                      : const PdfColor.fromInt(0xFFFF3B3B),
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 20),
        // Tableau des notes
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          children: [
            pw.TableRow(
              children: ['Matière', 'TD', 'TP', 'Exam', 'Moy.', 'Abs.']
                  .map((h) => pw.Container(
                        color: const PdfColor.fromInt(0xFF4F6EF7),
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(h,
                            style: pw.TextStyle(
                                color: PdfColors.white,
                                fontWeight: pw.FontWeight.bold,
                                fontSize: 11)),
                      ))
                  .toList(),
            ),
            ...notes.asMap().entries.map((e) {
              final n = e.value;
              String fmt(dynamic v) =>
                  v == null ? '—' : (v as num).toStringAsFixed(1);
              return pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: e.key.isOdd
                      ? const PdfColor.fromInt(0xFFF5F5F5)
                      : PdfColors.white,
                ),
                children: [
                  n['matiere']?.toString() ?? '—',
                  fmt(n['td']),
                  fmt(n['tp']),
                  fmt(n['exam']),
                  fmt(n['moyenne']),
                  '${n['absences'] ?? 0}',
                ]
                    .map((v) => pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(v,
                              style: const pw.TextStyle(fontSize: 11)),
                        ))
                    .toList(),
              );
            }),
          ],
        ),
        pw.SizedBox(height: 20),
        // Pied
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Moyenne générale : ${moyenne.toStringAsFixed(2)} / 20',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              'Mention : ${resultat.mention}',
              style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: const PdfColor.fromInt(0xFF4F6EF7)),
            ),
          ],
        ),
      ],
    ));

    return pdf.save();
  }

  /// Ouvre la feuille de partage (enregistrer, imprimer, envoyer).
  /// [origine] est obligatoire sur iPad, où la feuille est ancrée au bouton.
  Future<void> partager(
    Uint8List pdf, {
    required String nom,
    required Rect? origine,
  }) async {
    // Dossier temporaire : un relevé de notes n'a pas à rester sur l'appareil.
    final fichier = File('${(await getTemporaryDirectory()).path}/$nom.pdf');
    await fichier.writeAsBytes(pdf, flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(fichier.path, mimeType: 'application/pdf')],
      subject: 'Bulletin UniTrack',
      sharePositionOrigin: origine,
    ));
  }
}
