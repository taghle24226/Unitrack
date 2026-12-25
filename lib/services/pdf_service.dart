import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;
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

/// Contenu d'une pièce, déjà traduit et mis en forme.
class PieceImprimee {
  final String titre, numero, emetteurTitre, destinataireTitre, qr;
  final List<String> emetteur, destinataire, corps, colonnes, notes;
  final List<(String, String)> reperes, totaux;
  final List<List<String>> lignes;

  /// Porte la mention « démonstration ».
  final bool demonstration;
  const PieceImprimee({
    required this.titre,
    required this.numero,
    required this.emetteurTitre,
    required this.emetteur,
    required this.destinataireTitre,
    required this.destinataire,
    required this.demonstration,
    this.reperes = const [],
    this.corps = const [],
    this.colonnes = const [],
    this.lignes = const [],
    this.totaux = const [],
    this.notes = const [],
    this.qr = '',
  });
}

class PdfService {
  static final _arabe = RegExp(r'[\u0620-\u06D3\u0750-\u077F]');
  static final _lettre = RegExp(r'\p{L}', unicode: true);
  static final _ponctuationFinale = RegExp(r'^(.*[^.,;:،؛])([.,;:،؛]+)$');

  // Polices arabes du document en cours, normale et grasse.
  late pw.Font _policeArabe, _policeArabeGrasse;

  /// Texte dont le sens de lecture suit le contenu : un nom arabe reste lisible
  /// dans un bulletin français, et inversement.
  ///
  /// La bibliothèque traite l'arabe lettre par lettre quand la police change au
  /// milieu d'un texte : les lettres se détachent et l'ordre se perd. Chaque
  /// suite de mots est donc posée séparément, dans sa police et dans son sens.
  pw.Widget _texte(String texte, [pw.TextStyle? style]) {
    // Les séparateurs invisibles de l'interface n'ont pas de glyphe.
    final propre = texte
        .replaceAll(RegExp('[\u2066-\u2069]'), '')
        .replaceAll('\u202F', '\u00A0');
    if (!_arabe.hasMatch(propre)) {
      return pw.Text(propre, style: style, textDirection: pw.TextDirection.ltr);
    }
    return pw.Builder(builder: (context) {
      final base = pw.Theme.of(context).defaultTextStyle.merge(style);
      final gras = base.fontWeight == pw.FontWeight.bold;
      final arabe = base.copyWith(
        font: gras ? _policeArabeGrasse : _policeArabe,
        fontNormal: _policeArabe,
        fontBold: _policeArabeGrasse,
        fontFallback: [if (base.font case final f?) f],
      );
      return pw.Directionality(
        textDirection:
            Langue.arabe ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        child: pw.Wrap(
          spacing: base.fontSize! * 0.26,
          crossAxisAlignment: pw.WrapCrossAlignment.center,
          children: [
            for (final (suite, droite) in suites(propre, Langue.arabe))
              pw.Text(suite,
                  style: droite ? arabe : base,
                  textDirection:
                      droite ? pw.TextDirection.rtl : pw.TextDirection.ltr),
          ],
        ),
      );
    });
  }

  /// Suites de mots de même sens, dans l'ordre de lecture. Les mots du sens
  /// principal restent séparés, pour pouvoir passer à la ligne.
  @visibleForTesting
  static List<(String, bool droite)> suites(String texte, bool versGauche) {
    final suites = <(String, bool)>[];
    var ouverte = false; // suite de l'autre sens, à prolonger
    for (final mot in texte.split(RegExp(r'\s+')).where((m) => m.isNotEmpty)) {
      final arabe = _arabe.hasMatch(mot);
      final autreSens = versGauche ? !arabe : arabe;
      if (autreSens && ouverte) {
        suites.last = ('${suites.last.$1} $mot', arabe);
        continue;
      }
      // Un nombre seul ne commence pas une suite latine : « 1 · 2026 » suit le
      // sens de l'arabe qui l'entoure.
      ouverte = autreSens && (arabe || _lettre.hasMatch(mot));
      suites.add((mot, arabe));
    }
    return [
      for (final (suite, arabe) in suites)
        // Le point final d'une phrase arabe se place à gauche du nombre.
        if (versGauche && !arabe && _ponctuationFinale.hasMatch(suite))
          (
            suite.replaceFirstMapped(
                _ponctuationFinale, (m) => '${m[2]}${m[1]}'),
            false
          )
        else
          (suite, arabe),
    ];
  }

  /// Document vide, polices embarquées.
  Future<(pw.Document, pw.TextStyle)> _document(String titre) async {
    Future<pw.Font> police(String nom) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$nom.ttf'));
    final [base, gras, arabe, arabeGras] = await Future.wait([
      police('Roboto-Regular'),
      police('Roboto-Bold'),
      police('NotoSansArabic-Regular'),
      police('NotoSansArabic-Bold'),
    ]);
    _policeArabe = arabe;
    _policeArabeGrasse = arabeGras;
    final titreGras = pw.TextStyle(
        font: gras, fontFallback: [arabeGras], fontWeight: pw.FontWeight.bold);
    final pdf = pw.Document(
      title: titre,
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
    return (pdf, titreGras);
  }

  /// Contenu du bulletin officiel, tel qu'il a été figé à la publication. Les
  /// polices sont embarquées : celles du format PDF ne couvrent ni l'arabe ni
  /// tous les noms.
  Future<Uint8List> genererBulletin({
    required UserModel user,
    required ResultatModel resultat,
    String etablissement = '',
    Uint8List? logo,
  }) async {
    final (pdf, titreGras) = await _document('Bulletin ${user.nomComplet}');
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
        if (etablissement.isNotEmpty) ...[
          pw.Row(children: [
            if (logo != null) ...[
              pw.Image(pw.MemoryImage(logo), width: 40, height: 40),
              pw.SizedBox(width: 12),
            ],
            pw.Expanded(
                child: _texte(etablissement, titreGras.copyWith(fontSize: 14))),
          ]),
          pw.SizedBox(height: 14),
        ],
        _entete(user, resultat, titreGras, admis),
        pw.SizedBox(height: 20),
        _tableau(resultat, titreGras),
        pw.SizedBox(height: 20),
        // D'un seul tenant : pas de ligne isolée en haut d'une page.
        pw.Inseparable(child: _bilan(resultat, titreGras)),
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
                      t('Publié le {date}', {'date': jourInstant(r.publieAt!)}),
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

  /// Pièce commerciale ou administrative : devis, facture, reçu, avoir, bon,
  /// certificat. Rien n'y est calculé : elle reprend ce que le serveur a figé.
  /// [logo] : PNG de l'établissement émetteur.
  Future<Uint8List> genererPiece(PieceImprimee p, {Uint8List? logo}) async {
    final (pdf, gras) = await _document('${p.titre} ${p.numero}'.trim());
    const petit = pw.TextStyle(fontSize: 9, color: _gris);
    pw.Widget bloc(String titre, List<String> lignes) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _texte(titre, petit),
            pw.SizedBox(height: 3),
            for (final (i, l) in lignes.where((l) => l.isNotEmpty).indexed)
              _texte(l, i == 0 ? gras : null),
          ],
        );
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      textDirection: Langue.arabe ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      footer: (ctx) => pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.only(top: 12),
        child: _texte(
            '${p.titre} ${p.numero} · ${ctx.pageNumber}/${ctx.pagesCount}',
            petit),
      ),
      build: (_) => [
        if (p.demonstration) ...[
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(8),
            color: const PdfColor.fromInt(0xFFFFF1D6),
            child: _texte(
                t('Document de démonstration, sans valeur. Aucune somme réelle.'),
                gras.copyWith(fontSize: 10)),
          ),
          pw.SizedBox(height: 16),
        ],
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (logo != null) ...[
              pw.Image(pw.MemoryImage(logo), width: 46, height: 46),
              pw.SizedBox(width: 12),
            ],
            pw.Expanded(child: bloc(p.emetteurTitre, p.emetteur)),
            pw.SizedBox(width: 24),
            pw.Expanded(child: bloc(p.destinataireTitre, p.destinataire)),
          ],
        ),
        pw.SizedBox(height: 24),
        _texte(p.titre, gras.copyWith(fontSize: 22, color: _indigo)),
        if (p.numero.isNotEmpty) _texte(p.numero, gras.copyWith(fontSize: 13)),
        pw.SizedBox(height: 10),
        for (final (label, valeur) in p.reperes)
          if (valeur.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Row(children: [
                pw.SizedBox(width: 150, child: _texte(label, petit)),
                pw.Expanded(child: _texte(valeur)),
              ]),
            ),
        if (p.corps.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          for (final l in p.corps)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: _texte(l, const pw.TextStyle(fontSize: 12)),
            ),
        ],
        if (p.colonnes.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.Table(
            border: const pw.TableBorder(
                horizontalInside: pw.BorderSide(color: _fond, width: 1)),
            columnWidths: {
              for (var i = 0; i < p.colonnes.length; i++)
                i: pw.FlexColumnWidth(i == 0 ? 4 : 2),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _fond),
                children: [
                  for (final c in p.colonnes)
                    pw.Padding(
                        padding: const pw.EdgeInsets.all(7),
                        child: _texte(c, gras.copyWith(fontSize: 9))),
                ],
              ),
              for (final l in p.lignes)
                pw.TableRow(children: [
                  for (final c in l)
                    pw.Padding(
                        padding: const pw.EdgeInsets.all(7),
                        child: _texte(c, const pw.TextStyle(fontSize: 10))),
                ]),
            ],
          ),
        ],
        if (p.totaux.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          for (final (label, valeur) in p.totaux)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  _texte(label, petit),
                  pw.SizedBox(width: 16),
                  pw.SizedBox(width: 130, child: _texte(valeur, gras)),
                ],
              ),
            ),
        ],
        if (p.notes.isNotEmpty) ...[
          pw.SizedBox(height: 22),
          for (final n in p.notes.where((n) => n.isNotEmpty))
            pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: _texte(n, petit)),
        ],
        if (p.qr.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.BarcodeWidget(
              data: p.qr,
              barcode: pw.Barcode.qrCode(),
              width: 84,
              height: 84,
              drawText: false),
        ],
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
    String? sujet,
  }) async {
    // Dossier temporaire : un relevé de notes n'a pas à rester sur l'appareil.
    // Sur le web, le fichier est téléchargé si le navigateur ne sait pas le partager.
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(pdf, name: '$nom.pdf', mimeType: 'application/pdf')
      ],
      fileNameOverrides: ['$nom.pdf'],
      subject: sujet ?? t('Bulletin UniTrack'),
      sharePositionOrigin: origine,
    ));
  }
}
