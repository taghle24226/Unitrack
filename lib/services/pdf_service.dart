import 'dart:ui';

import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../core/l10n/langue.dart';
import '../core/utils/dates.dart';
import '../core/utils/nombres.dart';
import '../models/parse.dart';
import '../models/promo.dart';
import '../models/resultat_model.dart';
import '../models/user_model.dart';

const _indigo = PdfColor.fromInt(0xFF3B5BDB);
const _encre = PdfColor.fromInt(0xFF14213D);
const _gris = PdfColor.fromInt(0xFF5B6478);
const _fond = PdfColor.fromInt(0xFFF4F7FC);

class PdfService {
  static final _arabe = RegExp(r'[\u0600-\u06FF\u0750-\u077F]');

  /// Texte dont le sens de lecture suit le contenu : un nom arabe reste lisible
  /// dans un bulletin français, et inversement.
  static pw.Widget _texte(String texte, [pw.TextStyle? style]) {
    // Les séparateurs invisibles de l'interface n'ont pas de glyphe.
    final propre = texte.replaceAll(RegExp('[\u2066-\u2069]'), '');
    return pw.Text(
      propre,
      style: style,
      textDirection:
          _arabe.hasMatch(propre) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    );
  }

  /// Contenu du bulletin officiel, tel qu'il a été figé à la publication. Les
  /// polices sont embarquées : celles du format PDF ne couvrent ni l'arabe ni
  /// tous les noms.
  Future<Uint8List> genererBulletin({
    required UserModel user,
    required ResultatModel resultat,
  }) async {
    Future<pw.Font> police(String nom) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$nom.ttf'));
    final [base, gras, arabe, arabeGras] = await Future.wait([
      police('Roboto-Regular'),
      police('Roboto-Bold'),
      police('NotoSansArabic-Regular'),
      police('NotoSansArabic-Bold'),
    ]);
    final titreGras = pw.TextStyle(
        font: gras, fontFallback: [arabeGras], fontWeight: pw.FontWeight.bold);
    final pdf = pw.Document(
      title: 'Bulletin ${user.nomComplet}',
      theme:
          pw.ThemeData.withFont(base: base, bold: gras, fontFallback: [arabe])
              .copyWith(
        defaultTextStyle: pw.TextStyle(
            font: base,
            fontBold: gras,
            fontFallback: [arabe],
            color: _encre,
            fontSize: 11),
      ),
    );
    final admis = resultat.statut == 'Admis';

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      textDirection: Langue.arabe ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.only(top: 12),
        child: _texte(
          '${user.nomComplet} · ${resultat.semestre} ${resultat.anneeUniv} · '
          '${ctx.pageNumber}/${ctx.pagesCount}',
          const pw.TextStyle(fontSize: 9, color: _gris),
        ),
      ),
      build: (ctx) => [
        _entete(user, resultat, titreGras, admis),
        pw.SizedBox(height: 20),
        _tableau(resultat, titreGras),
        pw.SizedBox(height: 20),
        _bilan(resultat, titreGras),
      ],
    ));

    return pdf.save();
  }

  pw.Widget _entete(
      UserModel user, ResultatModel r, pw.TextStyle gras, bool admis) {
    final couleur = admis
        ? const PdfColor.fromInt(0xFF007A52)
        : const PdfColor.fromInt(0xFFB3261E);
    return pw.Column(children: [
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(20),
        decoration: const pw.BoxDecoration(
          color: _indigo,
          borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _texte(t('BULLETIN DE RÉSULTATS'),
                gras.copyWith(color: PdfColors.white, fontSize: 20)),
            _texte('${t(Semestre.label(r.semestre))} · ${r.anneeUniv}',
                const pw.TextStyle(color: PdfColors.white, fontSize: 13)),
          ],
        ),
      ),
      pw.SizedBox(height: 18),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Un nom très long passe à la ligne au lieu de pousser la décision
          // hors de la page.
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _texte(user.nomComplet, gras.copyWith(fontSize: 14)),
                pw.SizedBox(height: 2),
                _texte('${user.filiere} · ${user.niveau}'),
                if (r.publieAt != null)
                  _texte(
                      t('Publié le {date}', {'date': dateCourte(r.publieAt!)}),
                      const pw.TextStyle(color: _gris)),
                if (r.rectifie)
                  _texte(
                      t('Version {n}, rectifiée. Elle remplace les précédentes.',
                          {'n': r.version}),
                      const pw.TextStyle(color: _gris)),
              ],
            ),
          ),
          pw.SizedBox(width: 16),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: couleur),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: _texte(t(r.statut), gras.copyWith(color: couleur)),
          ),
        ],
      ),
    ]);
  }

  pw.Widget _tableau(ResultatModel r, pw.TextStyle gras) {
    String note(Object? v) => lireDouble(v)?.toStringAsFixed(2) ?? '—';
    pw.Widget cellule(String texte,
            {pw.TextStyle? style, bool gauche = false}) =>
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          alignment: gauche
              ? pw.AlignmentDirectional.centerStart
              : pw.Alignment.center,
          child: _texte(texte, style),
        );
    final entete = gras.copyWith(color: PdfColors.white, fontSize: 10);
    final connue = r.lignes.any((l) => r.matiereValidee(l) != null);
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      columnWidths: {
        0: const pw.FlexColumnWidth(4),
        for (var i = 1; i < 9; i++) i: const pw.FlexColumnWidth(1.15),
      },
      children: [
        // Répété en haut de chaque page.
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: _indigo),
          children: [
            cellule(t('Matière'), style: entete, gauche: true),
            for (final c in [
              t('Coef.'),
              'TD',
              'TP',
              t('Exam.'),
              t('Moy.'),
              t('Créd.'),
              if (connue) t('Acquis'),
              t('Abs.'),
            ])
              cellule(c, style: entete),
          ],
        ),
        for (final (i, l) in r.lignes.indexed)
          pw.TableRow(
            decoration:
                pw.BoxDecoration(color: i.isOdd ? _fond : PdfColors.white),
            children: [
              cellule('${l['matiere'] ?? '—'}', gauche: true),
              cellule('${l['coefficient'] ?? '—'}'),
              cellule(note(l['td'])),
              cellule(note(l['tp'])),
              cellule(note(l['exam'])),
              cellule(note(l['moyenne']), style: gras.copyWith(fontSize: 11)),
              cellule('${l['credits'] ?? '—'}'),
              if (connue)
                cellule(switch (r.matiereValidee(l)) {
                  true => t('Oui'),
                  false => t('Non'),
                  null => '—',
                }),
              cellule('${l['absences'] ?? 0}'),
            ],
          ),
      ],
    );
  }

  pw.Widget _bilan(ResultatModel r, pw.TextStyle gras) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Wrap(spacing: 28, runSpacing: 8, children: [
            for (final (label, valeur) in [
              (
                t('Moyenne générale'),
                '${moyenneTexte(r.moyenneGenerale, seuil: r.seuilSemestre)} / 20'
              ),
              (t('Mention'), t(r.mention)),
              (t('Crédits du semestre'), '${r.credits}'),
            ])
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _texte(label, const pw.TextStyle(fontSize: 9, color: _gris)),
                  _texte(valeur, gras.copyWith(fontSize: 14)),
                ],
              ),
          ]),
          if (r.seuilSemestre != null && r.seuilMatiere != null) ...[
            pw.SizedBox(height: 10),
            _texte(
                t(
                    'Barème appliqué : semestre validé à partir de {semestre}, '
                    'matière à partir de {matiere}.',
                    {
                      'semestre': nombre(r.seuilSemestre!),
                      'matiere': nombre(r.seuilMatiere!),
                    }),
                const pw.TextStyle(fontSize: 9, color: _gris)),
          ],
          if (r.lignes.any((l) => l['incomplete'] == true)) ...[
            pw.SizedBox(height: 4),
            _texte(
                t('Une note absente (—) a été comptée 0 lors de la publication.'),
                const pw.TextStyle(fontSize: 9, color: _gris)),
          ],
        ],
      );

  /// Ouvre la feuille de partage (enregistrer, imprimer, envoyer).
  /// [origine] est obligatoire sur iPad, où la feuille est ancrée au bouton.
  Future<void> partager(
    Uint8List pdf, {
    required String nom,
    required Rect? origine,
  }) async {
    // Dossier temporaire : un relevé de notes n'a pas à rester sur l'appareil.
    // Sur le web, le fichier est téléchargé si le navigateur ne sait pas le partager.
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(pdf, name: '$nom.pdf', mimeType: 'application/pdf')
      ],
      fileNameOverrides: ['$nom.pdf'],
      subject: t('Bulletin UniTrack'),
      sharePositionOrigin: origine,
    ));
  }
}
