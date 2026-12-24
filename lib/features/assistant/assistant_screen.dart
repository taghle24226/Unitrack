import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/assistant_provider.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/widgets/ui.dart';
import '../../models/cours_model.dart';
import '../../services/assistant/assistant.dart';
import '../../services/recherche/passage.dart';
import '../recherche/passage_widgets.dart';
import '../recherche/recherche_screen.dart';

enum _Mode { question, fiche, quiz }

/// Révision à partir des cours accessibles : questions, fiches et quiz.
class AssistantScreen extends ConsumerStatefulWidget {
  /// Limite les sources aux supports d'une classe ; vide : tous les cours.
  final String classeId;
  const AssistantScreen({super.key, this.classeId = ''});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _champ = TextEditingController();
  _Mode _mode = _Mode.question;
  String? _source;
  bool _enCours = false;
  int _demande = 0;

  String _question = '';
  ReponseAssistant? _reponse;
  (List<PointFiche>, bool)? _fiche;
  (List<QuestionQuiz>, bool)? _quiz;
  final _choisies = <int, int>{};

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  /// Passages permis ici : ceux de la classe quand il y en a une.
  List<Passage> _permis(List<Passage> passages) {
    if (widget.classeId.isEmpty) return passages;
    final ids = {
      for (final c
          in ref.read(coursClasseProvider(widget.classeId)).valueOrNull ??
              const <CoursModel>[])
        c.id,
    };
    return [
      for (final p in passages)
        if (ids.contains(p.source.id.split('/').first)) p,
    ];
  }

  void _effacer() {
    _demande++;
    _enCours = false;
    _reponse = null;
    _fiche = null;
    _quiz = null;
    _choisies.clear();
  }

  /// Lance un calcul et ignore son résultat si l'écran a changé entre-temps.
  Future<void> _lancer<T>(
      Future<T> Function() calcul, void Function(T) garder) async {
    setState(() {
      _effacer();
      _enCours = true;
    });
    final demande = _demande;
    try {
      final resultat = await calcul();
      if (mounted && demande == _demande) setState(() => garder(resultat));
    } catch (e) {
      if (mounted && demande == _demande) {
        afficherMessage(context, messageErreurAssistant, erreur: true);
      }
    } finally {
      if (mounted && demande == _demande) setState(() => _enCours = false);
    }
  }

  static String get messageErreurAssistant =>
      t('La demande n\'a pas abouti. Réessayez.');

  Future<void> _demander() async {
    final question = _champ.text.trim();
    if (question.isEmpty) return;
    FocusScope.of(context).unfocus();
    await _lancer(() async {
      final resultats =
          await ref.read(resultatsRechercheProvider(question).future);
      final permis = _permis([for (final r in resultats) r.passage]).toSet();
      return ref.read(assistantProvider).repondre(question, [
        for (final r in resultats)
          if (r.passage.source.type != TypeSource.devoir &&
              permis.contains(r.passage))
            r,
      ]);
    }, (r) {
      _question = question;
      _reponse = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Un cours retiré emporte ce qui en avait été tiré.
    ref.listen(passagesAssistantProvider, (avant, apres) {
      final ids = {for (final p in apres) p.source.id};
      if (avant != null && avant.any((p) => !ids.contains(p.source.id))) {
        setState(_effacer);
      }
    });
    return Scaffold(
      appBar: barreApp(t('Assistant de révision'), accueil: AppRoutes.splash),
      body: ref.watch(experimentalProvider.select((e) => e.assistant))
          ? VueAsync(
              valeur: ref.watch(indexProvider),
              reessayer: () => ref.invalidate(contenusProvider),
              contenu: _contenu,
            )
          : EtatVide(
              icone: Icons.auto_stories_rounded,
              titre: t('Assistant désactivé'),
              message: t('Vous pouvez le réactiver dans les paramètres.'),
            ),
    );
  }

  Widget _contenu(EtatIndex etat) {
    if (widget.classeId.isNotEmpty) {
      ref.watch(coursClasseProvider(widget.classeId));
    }
    final passages = _permis(ref.watch(passagesAssistantProvider));
    return ListView(
      padding: margesPage(context),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<_Mode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                  value: _Mode.question,
                  icon: const Icon(Icons.question_answer_rounded),
                  label: Text(t('Question'))),
              ButtonSegment(
                  value: _Mode.fiche,
                  icon: const Icon(Icons.article_rounded),
                  label: Text(t('Fiche'))),
              ButtonSegment(
                  value: _Mode.quiz,
                  icon: const Icon(Icons.quiz_rounded),
                  label: Text(t('Quiz'))),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() {
              _effacer();
              _mode = s.first;
            }),
          ),
        ),
        const SizedBox(height: 16),
        if (widget.classeId.isNotEmpty) ...[
          BandeauInfo(
              t('Réponses limitées aux documents de « {classe} ».', {
                'classe': ref
                        .watch(classeProvider(widget.classeId))
                        .valueOrNull
                        ?.texte('nom') ??
                    '',
              }),
              icone: Icons.groups_rounded),
          const SizedBox(height: 12),
        ],
        if (passages.isEmpty && etat.enAttente == 0)
          EtatVide(
            icone: Icons.auto_stories_rounded,
            titre: t('Aucun cours à réviser'),
            message: t('L\'assistant s\'appuie sur les cours publiés par vos '
                'enseignants.'),
          )
        else ...[
          if (_mode == _Mode.question)
            ..._vueQuestion()
          else
            ..._vueCours(passages),
          if (_enCours)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                  child: CircularProgressIndicator(
                      semanticsLabel: t('Chargement'))),
            ),
          if (_fiche case final f?) ..._vueFiche(f),
          if (_quiz case final q?) ..._vueQuiz(q),
        ],
        EtatIndexation(etat),
      ],
    );
  }

  // ── Question ──────────────────────────────────────────────────────────────

  List<Widget> _vueQuestion() {
    final r = _reponse;
    return [
      TextField(
        controller: _champ,
        minLines: 1,
        maxLines: 4,
        maxLength: 300,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _demander(),
        decoration: InputDecoration(
          labelText: t('Votre question sur un cours'),
          counterText: '',
          suffixIcon: IconButton(
            tooltip: t('Demander'),
            icon: const Icon(Icons.arrow_upward_rounded),
            onPressed: _enCours ? null : _demander,
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (r == null && !_enCours)
        BandeauInfo(t('Les réponses viennent uniquement de vos cours, avec la '
            'page et l\'extrait. Vos notes et vos discussions ne sont jamais '
            'lues.'))
      else if (r != null && r.trouvee) ...[
        Carte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TexteLibre(r.texte!,
                  style: TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: context.textPrimaryColor)),
              const SizedBox(height: 10),
              _Origine(r.redigee),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TitreSection(t('Sources')),
        const SizedBox(height: 8),
        for (final (i, c) in r.citations.indexed)
          _CarteCitation(c, _question, numero: i + 1),
      ] else if (r != null) ...[
        EtatVide(
          icone: Icons.search_off_rounded,
          titre: t('Réponse absente de vos cours'),
          message: t('Aucun passage ne répond clairement à cette question.'),
        ),
        if (r.proches.isNotEmpty) ...[
          TitreSection(t('Passages voisins')),
          const SizedBox(height: 8),
          for (final p in r.proches) CartePassage(p, _question),
        ],
      ],
    ];
  }

  // ── Fiche et quiz ─────────────────────────────────────────────────────────

  List<Widget> _vueCours(List<Passage> passages) {
    final sources = {for (final p in passages) p.source.id: p.source};
    final choisie = sources.containsKey(_source) ? _source : null;
    final retenus = [
      for (final p in passages)
        if (p.source.id == choisie) p,
    ];
    return [
      DropdownButtonFormField<String>(
        initialValue: choisie,
        isExpanded: true,
        decoration: InputDecoration(labelText: t('Cours ou document')),
        items: [
          for (final s in sources.values)
            DropdownMenuItem(
              value: s.id,
              child: Text('${s.titre} · ${s.matiere}',
                  overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() {
          _effacer();
          _source = v;
        }),
      ),
      const SizedBox(height: 16),
      GradientButton(
        icone: Icons.auto_awesome_rounded,
        label: _mode == _Mode.fiche ? t('Créer la fiche') : t('Créer le quiz'),
        onPressed: choisie == null || _enCours
            ? null
            : () => _mode == _Mode.fiche
                ? _lancer(() => ref.read(assistantProvider).fiche(retenus),
                    (f) => _fiche = f)
                : _lancer(
                    () => ref.read(assistantProvider).quiz(retenus,
                        graine: DateTime.now().millisecondsSinceEpoch),
                    (q) => _quiz = q),
      ),
      const SizedBox(height: 16),
    ];
  }

  List<Widget> _vueFiche((List<PointFiche>, bool) fiche) {
    final (points, redigee) = fiche;
    if (points.isEmpty) return [_tropCourt()];
    return [
      _Origine(redigee),
      const SizedBox(height: 8),
      for (final p in points)
        Carte(
          margin: const EdgeInsets.only(bottom: 12),
          onTap: () => ouvrirPassage(context, p.source.passage, ''),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TexteLibre(p.texte,
                  style: TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      color: context.textPrimaryColor)),
              if (redigee) ...[
                const SizedBox(height: 6),
                _Extrait(p.source.extrait),
              ],
              const SizedBox(height: 6),
              _Situation(p.source.passage),
            ],
          ),
        ),
    ];
  }

  List<Widget> _vueQuiz((List<QuestionQuiz>, bool) quiz) {
    final (questions, redigee) = quiz;
    if (questions.isEmpty) return [_tropCourt()];
    final justes = [
      for (final e in _choisies.entries)
        if (questions[e.key].bonne == e.value) e,
    ].length;
    return [
      _Origine(redigee),
      const SizedBox(height: 8),
      for (final (i, q) in questions.indexed)
        _CarteQuiz(
          question: q,
          numero: i + 1,
          choisie: _choisies[i],
          onChoix: (c) => setState(() => _choisies[i] = c),
        ),
      if (_choisies.length == questions.length)
        BandeauInfo(
          t(
              '{n} bonnes réponses sur {total}. Ce score n\'est ni enregistré ni '
              'transmis.',
              {'n': justes, 'total': questions.length}),
          icone: Icons.emoji_events_rounded,
        ),
    ];
  }

  Widget _tropCourt() => EtatVide(
        icone: Icons.short_text_rounded,
        titre: t('Pas assez de texte'),
        message: t('Ce contenu est trop court. Choisissez un autre cours.'),
      );
}

/// Dit d'où vient le texte : recopié du cours, ou écrit par un modèle.
class _Origine extends StatelessWidget {
  final bool redigee;
  const _Origine(this.redigee);

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
              redigee ? Icons.auto_awesome_rounded : Icons.format_quote_rounded,
              size: 16,
              color: context.textSecondaryColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              redigee
                  ? t('Rédigé par un modèle local. Vérifiez avec les extraits.')
                  : t('Extraits recopiés de vos cours.'),
              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
            ),
          ),
        ],
      );
}

class _Extrait extends StatelessWidget {
  final String texte;
  const _Extrait(this.texte);

  @override
  Widget build(BuildContext context) => TexteLibre('« $texte »',
      style: TextStyle(
          fontSize: 13,
          height: 1.5,
          fontStyle: FontStyle.italic,
          color: context.textSecondaryColor));
}

class _Situation extends StatelessWidget {
  final Passage passage;
  const _Situation(this.passage);

  @override
  Widget build(BuildContext context) =>
      Text([passage.source.titre, situation(passage)].join(' · '),
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.textSecondaryColor));
}

class _CarteCitation extends StatelessWidget {
  final Citation citation;
  final String question;
  final int numero;
  const _CarteCitation(this.citation, this.question, {required this.numero});

  @override
  Widget build(BuildContext context) => Carte(
        margin: const EdgeInsets.only(bottom: 12),
        onTap: () => ouvrirPassage(context, citation.passage, question),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: _Situation(citation.passage)),
              Icon(Icons.chevron_right_rounded, color: context.textHintColor),
            ]),
            const SizedBox(height: 6),
            _Extrait(citation.extrait),
          ],
        ),
      );
}

class _CarteQuiz extends StatelessWidget {
  final QuestionQuiz question;
  final int numero;
  final int? choisie;
  final ValueChanged<int> onChoix;
  const _CarteQuiz({
    required this.question,
    required this.numero,
    required this.choisie,
    required this.onChoix,
  });

  @override
  Widget build(BuildContext context) {
    final repondu = choisie != null;
    return Carte(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('Question {n}', {'n': numero}),
              style:
                  TextStyle(fontSize: 12, color: context.textSecondaryColor)),
          const SizedBox(height: 4),
          TexteLibre(question.enonce,
              style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 8),
          for (final (i, choix) in question.choix.indexed)
            _Choix(
              choix,
              // Juste, faux, ou neutre avant la réponse.
              verdict: !repondu
                  ? null
                  : i == question.bonne
                      ? true
                      : i == choisie
                          ? false
                          : null,
              onTap: repondu ? null : () => onChoix(i),
            ),
          if (repondu) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                  choisie == question.bonne
                      ? t('Bonne réponse')
                      : t('Réponse attendue : {r}',
                          {'r': question.choix[question.bonne]}),
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor)),
            ),
            const SizedBox(height: 6),
            _Extrait(question.justification.extrait),
            const SizedBox(height: 6),
            _Situation(question.justification.passage),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () =>
                    ouvrirPassage(context, question.justification.passage, ''),
                child: Text(t('Voir dans le cours')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Choix extends StatelessWidget {
  final String texte;
  final bool? verdict;
  final VoidCallback? onTap;
  const _Choix(this.texte, {this.verdict, this.onTap});

  @override
  Widget build(BuildContext context) {
    final couleur = switch (verdict) {
      true => AppColors.success,
      false => AppColors.danger,
      null => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          alignment: AlignmentDirectional.centerStart,
          foregroundColor: context.textPrimaryColor,
          disabledForegroundColor: context.textPrimaryColor,
          side: BorderSide(
              color: couleur ?? context.borderColor,
              width: couleur == null ? 1 : 2),
        ),
        child: Row(children: [
          Expanded(child: TexteLibre(texte)),
          if (verdict != null)
            Icon(verdict! ? Icons.check_rounded : Icons.close_rounded,
                color: context.encre(couleur!),
                semanticLabel: verdict! ? t('Juste') : t('Faux')),
        ]),
      ),
    );
  }
}
