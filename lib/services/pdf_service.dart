import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../models/user_model.dart';

class PdfService {
  Future<File> genererBulletin({
    required UserModel user,
    required List<Map<String, dynamic>> notes,
    required double moyenne,
    required String mention,
    required String semestre,
    required String anneeUniv,
    required DateTime datePublication,
  }) async {
    final pdf = pw.Document();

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
                style: pw.TextStyle(color: PdfColors.white, fontSize: 20, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                '$anneeUniv — $semestre',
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
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text('${user.filiere} — ${user.niveau}'),
                pw.Text('Publié le ${datePublication.toLocal().toString().split(' ')[0]}'),
              ],
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: pw.BoxDecoration(
                color: moyenne >= 10
                    ? const PdfColor.fromInt(0xFFE0FAF1)
                    : const PdfColor.fromInt(0xFFFFECEE),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                moyenne >= 10 ? 'ADMIS(E)' : 'AJOURNÉ(E)',
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: moyenne >= 10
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
              String fmt(dynamic v) => v == null ? '—' : (v as num).toStringAsFixed(1);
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
                          child: pw.Text(v, style: const pw.TextStyle(fontSize: 11)),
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
              'Mention : $mention',
              style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: const PdfColor.fromInt(0xFF4F6EF7)),
            ),
          ],
        ),
      ],
    ));

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/bulletin_${user.uid}.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> partager(File file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Bulletin UniTrack',
      ),
    );
  }

  Future<void> previsualiser(File file, context) async {
    await Printing.layoutPdf(onLayout: (_) => file.readAsBytes());
  }
}
