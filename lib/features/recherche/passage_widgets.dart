import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/widgets/note_widgets.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/verre.dart';
import '../../services/recherche/index_lexical.dart';
import '../../services/recherche/passage.dart';
import 'lecteur_pdf_screen.dart';

IconData iconeSource(TypeSource type) => switch (type) {
      TypeSource.cours => Icons.menu_book_rounded,
      TypeSource.devoir => Icons.assignment_rounded,
      TypeSource.ressource => Icons.picture_as_pdf_rounded,
    };

String nomTypeSource(TypeSource type) => switch (type) {
      TypeSource.cours => t('Cours'),
      TypeSource.devoir => t('Devoirs'),
      TypeSource.ressource => t('Ressources'),
    };

/// « Algorithmique · page 3 · 2.1 Tri fusion »
String situation(Passage p) => [
      if (p.source.matiere.isNotEmpty) p.source.matiere,
      if (p.page != null) t('page {n}', {'n': p.page}),
      if (p.section.isNotEmpty) p.section,
    ].join(' · ');

/// Texte où les mots de la question ressortent.
class TexteSurligne extends StatelessWidget {
  final String texte, question;
  final int? lignes;
  const TexteSurligne(this.texte, this.question, {super.key, this.lignes});

  @override
  Widget build(BuildContext context) {
    final morceaux = <TextSpan>[];
    var fin = 0;
    for (final (d, f) in Mots.positions(texte, question)) {
      morceaux
        ..add(TextSpan(text: texte.substring(fin, d)))
        ..add(TextSpan(
          text: texte.substring(d, f),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: context.textPrimaryColor,
            backgroundColor:
                context.accentFond.withAlpha(context.isDark ? 90 : 36),
          ),
        ));
      fin = f;
    }
    morceaux.add(TextSpan(text: texte.substring(fin)));
    return Text.rich(
      TextSpan(children: morceaux),
      maxLines: lignes,
      overflow: lignes == null ? null : TextOverflow.ellipsis,
      textDirection: TexteLibre.sens(texte),
      style: TextStyle(
          fontSize: 13, height: 1.5, color: context.textSecondaryColor),
    );
  }
}

/// Extrait trouvé, avec sa source. Un appui ouvre l'original.
class CartePassage extends ConsumerWidget {
  final Passage passage;
  final String question;

  /// Numéro de citation dans une réponse.
  final int? numero;

  /// Aucun mot en commun avec la question : le lien vient du modèle.
  final bool parSens;
  const CartePassage(this.passage, this.question,
      {super.key, this.numero, this.parSens = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Carte(
        margin: const EdgeInsets.only(bottom: 12),
        onTap: () => ouvrirPassage(context, passage, question),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              if (numero == null)
                Icon(iconeSource(passage.source.type),
                    size: 20, color: context.accent)
              else
                Avatar('$numero', rayon: 12),
              const SizedBox(width: 10),
              Expanded(
                child: TexteLibre(passage.source.titre,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor)),
              ),
              Icon(Icons.chevron_right_rounded, color: context.textHintColor),
            ]),
            const SizedBox(height: 4),
            Text(situation(passage),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondaryColor)),
            if (parSens) ...[
              const SizedBox(height: 6),
              Etiquette(t('Proche par le sens'), couleur: context.accentFond),
            ],
            const SizedBox(height: 8),
            TexteSurligne(passage.texte, question, lignes: 5),
          ],
        ),
      );
}

/// Ouvre l'original : la page du PDF, ou le texte complet du cours.
Future<void> ouvrirPassage(
    BuildContext context, Passage passage, String question) async {
  if (passage.source.url != null && passage.page != null) {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => LecteurPdfScreen(passage: passage)));
    return;
  }
  // Le panneau se ferme d'abord : un écran ne s'ouvre que depuis celui du dessus.
  final route = await ouvrirPanneau<String>(
      context, (_) => _TexteOriginal(passage, question));
  if (route != null && context.mounted) context.ouvrir(route);
}

class _TexteOriginal extends ConsumerStatefulWidget {
  final Passage passage;
  final String question;
  const _TexteOriginal(this.passage, this.question);

  @override
  ConsumerState<_TexteOriginal> createState() => _TexteOriginalState();
}

class _TexteOriginalState extends ConsumerState<_TexteOriginal> {
  final _cible = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _cible.currentContext;
      if (c != null) {
        Scrollable.ensureVisible(c,
            alignment: 0.2, duration: dureeAnimation(c));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.passage.source;
    final passages = ref
            .watch(indexProvider)
            .valueOrNull
            ?.index
            .lexical
            .passages
            .where(
                (p) => p.source.id == source.id && p.source.type == source.type)
            .toList() ??
        const <Passage>[];
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(source.titre,
              style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 4),
          Text('${nomTypeSource(source.type)} · ${source.matiere}',
              style:
                  TextStyle(fontSize: 13, color: context.textSecondaryColor)),
          const SizedBox(height: 16),
          for (final p in passages)
            Container(
              key: p.reference == widget.passage.reference ? _cible : null,
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: p.reference == widget.passage.reference
                        ? context.accent
                        : context.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (p.section.isNotEmpty) ...[
                    Text(p.section,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: context.textPrimaryColor)),
                    const SizedBox(height: 4),
                  ],
                  TexteSurligne(p.texte, widget.question),
                ],
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, source.route),
            icon: const Icon(Icons.open_in_full_rounded, size: 18),
            label: Text(source.type == TypeSource.devoir
                ? t('Ouvrir le devoir')
                : t('Ouvrir la matière')),
          ),
        ],
      ),
    );
  }
}
