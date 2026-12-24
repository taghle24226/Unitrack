import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/logo.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/promo.dart';
import '../../../models/publication_model.dart';
import '../../../models/resultat_model.dart';
import '../../../models/user_model.dart';
import '../../../services/auth_service.dart';
import '../../../services/pdf_service.dart';
import '../../../services/periode_notes.dart';
import '../../auth/providers/session_provider.dart';

typedef Apercu = ({
  List<(UserModel, ResultatModel)> lignes,

  /// Dossiers avec au moins une note manquante, comptée 0.
  int incomplets,

  /// Notes sans année, laissées de côté faute de certitude.
  int ambigues,
  int matieres,

  /// Résultats publiés avant le versionnement, sans dossier de publication.
  List<ResultatModel> anciens,
});

typedef CleApercu = ({Promo promo, String semestre, String annee});

/// Résultats calculés à partir des notes saisies, avant publication.
final apercuResultatsProvider =
    FutureProvider.autoDispose.family<Apercu, CleApercu>((ref, cle) async {
  final calcul = ref.watch(calculProvider);
  final repo = ref.watch(repositoryProvider);
  final (etudiants, toutes, config) = await (
    ref.watch(etudiantsPromoProvider(cle.promo).future),
    ref.watch(matieresPromoProvider(cle.promo).future),
    ref.watch(configCalculProvider.future),
  ).wait;
  final matieres = toutes.where((m) => m.semestre == cle.semestre).toList();
  if (matieres.isEmpty) {
    return (
      lignes: <(UserModel, ResultatModel)>[],
      incomplets: 0,
      ambigues: 0,
      matieres: 0,
      anciens: <ResultatModel>[],
    );
  }
  final precedente = Semestre.anneePrecedente(cle.annee);
  final ((notes, absences), publies, passes) = await (
    repo.notesEtAbsences([for (final m in matieres) m.id]),
    repo.resultatsPublies(cle.annee, cle.semestre),
    repo.resultatsPublies(precedente, cle.semestre),
  ).wait;
  final inscrits = {for (final e in etudiants) e.uid};
  // Un redoublant a déjà un résultat pour ces matières : une ancienne note
  // sans année pourrait dater de sa première inscription.
  final (:retenues, :ambigues) = notesDePeriode(
    notes.where((n) => inscrits.contains(n.etudiantId)),
    cle.annee,
    dejaPubliees: matieresDejaPubliees(
        passes, cle.annee, {for (final m in matieres) m.id: m.nom}),
  );
  final notesAnnee = retenues.values.toList();
  final absencesAnnee =
      absences.where((a) => a.anneeUniv == cle.annee).toList();
  final maintenant = ref.watch(horlogeProvider)();
  return (
    lignes: [
      for (final e in etudiants)
        (
          e,
          calcul.calculerResultat(
            etudiantId: e.uid,
            semestre: cle.semestre,
            anneeUniv: cle.annee,
            matieres: matieres,
            notes: notesAnnee,
            absences: absencesAnnee,
            config: config,
            publieAt: maintenant,
          ),
        ),
    ],
    incomplets: etudiants
        .where((e) => matieres
            .any((m) => calcul.notesManquantes(retenues[(e.uid, m.id)], m)))
        .length,
    ambigues: ambigues.length,
    matieres: matieres.length,
    anciens: [
      for (final r in publies)
        if (r.publicationId.isEmpty && inscrits.contains(r.etudiantId)) r,
    ],
  );
});

class PublierResultatsScreen extends ConsumerStatefulWidget {
  /// Sélection à l'ouverture, depuis l'accueil.
  final Promo? promo;
  final String? semestre;
  final List<Promo> promos;
  const PublierResultatsScreen(
      {super.key, required this.promos, this.promo, this.semestre});

  @override
  ConsumerState<PublierResultatsScreen> createState() =>
      _PublierResultatsScreenState();
}

class _PublierResultatsScreenState extends ConsumerState<PublierResultatsScreen>
    with SoumissionMixin {
  late CleApercu _cle = (
    promo: widget.promos.contains(widget.promo)
        ? widget.promo!
        : widget.promos.first,
    semestre: ref.read(codesSemestresProvider).contains(widget.semestre)
        ? widget.semestre!
        : ref.read(semestreCalendrierProvider),
    annee: ref.read(anneeEnCoursProvider),
  );
  double _avancement = 0;

  static Color _couleur(String statut) => switch (statut) {
        'Admis' => AppColors.success,
        'Rattrapage' => AppColors.amber,
        _ => AppColors.danger,
      };

  String get _idPublication =>
      PublicationModel.idPour(_cle.annee, _cle.semestre, _cle.promo.id);

  /// Version visible des étudiants (0 : rien n'est publié).
  int _versionVisible(PublicationModel? p, Apercu a) =>
      p?.versionFinale ?? (a.anciens.isEmpty ? 0 : 1);

  Future<void> _publier(Apercu apercu, PublicationModel? publication) async {
    final n = apercu.lignes.length;
    final visible = _versionVisible(publication, apercu);
    final reprise = publication?.interrompue ?? false;
    final alertes = [
      if (apercu.incomplets > 0)
        tn(
            apercu.incomplets,
            'Attention : {n} dossier est incomplet. Chaque note absente compte pour 0.',
            'Attention : {n} dossiers sont incomplets. Chaque note absente compte pour 0.'),
      if (apercu.ambigues > 0)
        tn(apercu.ambigues, '{n} ancienne note sans année n\'est pas comptée.',
            '{n} anciennes notes sans année ne sont pas comptées.'),
    ];
    final motif = await showDialog<String>(
      context: context,
      builder: (_) => _DialoguePublication(
        titre: visible == 0
            ? t('Publier les résultats ?')
            : t('Rectifier les résultats ?'),
        message: [
          tn(n, '{n} étudiant de {promo} verra son bulletin du {semestre}.',
              '{n} étudiants de {promo} verront leur bulletin du {semestre}.', {
            'promo': _cle.promo.label,
            'semestre': t(Semestre.label(_cle.semestre)).toLowerCase(),
          }),
          ...alertes,
          if (visible > 0)
            t('La version {n} reste dans l\'historique avec votre motif.',
                {'n': visible}),
        ].join('\n\n'),
        motifRequis: visible > 0,
        motifInitial: reprise ? publication!.motif : '',
        danger: alertes.isNotEmpty || visible > 0,
      ),
    );
    if (motif == null || !mounted) return;
    final auteur = ref.read(currentUserProvider).valueOrNull;
    if (auteur == null) return;
    setState(() => _avancement = 0);
    final ok = await soumettre(
      () => ref.read(publicationServiceProvider).publier(
            anneeUniv: _cle.annee,
            semestre: _cle.semestre,
            promoId: _cle.promo.id,
            resultats: [for (final (_, r) in apercu.lignes) r],
            auteur: auteur,
            versionVue: visible,
            motif: motif,
            reprendre: reprise,
            anciens: apercu.anciens,
            progression: (v) {
              if (mounted) setState(() => _avancement = v);
            },
          ),
      succes: visible == 0 ? t('Résultats publiés') : t('Résultats rectifiés'),
      enLigne: true,
    );
    // L'aperçu repart de ce qui est réellement publié.
    if (mounted) ref.invalidate(apercuResultatsProvider(_cle));
    if (ok && mounted) setState(() => _avancement = 0);
  }

  @override
  Widget build(BuildContext context) {
    final annee = ref.watch(anneeEnCoursProvider);
    return Scaffold(
      appBar: barreApp(t('Publier les résultats'),
          accueil: AppRoutes.dashboardScolarite),
      body: Column(
        children: [
          Padding(
            padding: margesPage(context).copyWith(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelecteurPromo(
                  promos: widget.promos,
                  promo: _cle.promo,
                  onChange: envoi
                      ? null
                      : (p) => setState(() => _cle = (
                            promo: p,
                            semestre: _cle.semestre,
                            annee: _cle.annee
                          )),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    ChoixPastilles<String>(
                      options: [
                        for (final s in ref.watch(codesSemestresProvider))
                          (s, t(Semestre.label(s))),
                      ],
                      valeur: _cle.semestre,
                      onChange: envoi
                          ? null
                          : (s) => setState(() => _cle = (
                                promo: _cle.promo,
                                semestre: s,
                                annee: _cle.annee
                              )),
                    ),
                    ChoixPastilles<String>(
                      options: [
                        for (final a in [
                          annee,
                          Semestre.anneePrecedente(annee)
                        ])
                          (a, a),
                      ],
                      valeur: _cle.annee,
                      onChange: envoi
                          ? null
                          : (a) => setState(() => _cle = (
                                promo: _cle.promo,
                                semestre: _cle.semestre,
                                annee: a
                              )),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: VueAsync(
              valeur: combiner(
                [
                  ref.watch(apercuResultatsProvider(_cle)),
                  ref.watch(publicationProvider(_idPublication)),
                ],
                () => (
                  ref.watch(apercuResultatsProvider(_cle)).requireValue,
                  ref.watch(publicationProvider(_idPublication)).valueOrNull,
                ),
              ),
              reessayer: () {
                ref.invalidate(apercuResultatsProvider(_cle));
                ref.invalidate(publicationProvider(_idPublication));
              },
              contenu: (d) => _apercu(d.$1, d.$2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _apercu(Apercu apercu, PublicationModel? publication) {
    if (apercu.matieres == 0) {
      return EtatVide(
        icone: Icons.book_rounded,
        titre: t('Aucune matière pour ce semestre'),
        message:
            t('Créez d\'abord les modules et matières de cette promotion.'),
        action: OutlinedButton(
          onPressed: () => context.ouvrir(AppRoutes.credits),
          child: Text(t('Gérer les matières')),
        ),
      );
    }
    if (apercu.lignes.isEmpty) {
      return EtatVide(
          icone: Icons.groups_rounded,
          titre: t('Aucun étudiant dans cette promotion'));
    }
    int nombreDe(String statut) =>
        apercu.lignes.where((l) => l.$2.statut == statut).length;
    final visible = _versionVisible(publication, apercu);
    final interrompue = (publication?.interrompue ?? false) && !envoi;
    final liste = ListView(
      padding: margesPage(context),
      children: [
        _EtatPublication(
          publication: publication,
          visible: visible,
          enCours: envoi,
          onHistorique:
              publication == null ? null : () => _historique(publication.id),
        ),
        const SizedBox(height: 14),
        Row(children: [
          for (final (i, s)
              in const ['Admis', 'Rattrapage', 'Ajourné'].indexed) ...[
            if (i > 0) const SizedBox(width: 10),
            Compteur(
                label: t(s), valeur: '${nombreDe(s)}', couleur: _couleur(s)),
          ],
        ]),
        const SizedBox(height: 14),
        if (apercu.incomplets > 0)
          BandeauInfo(
            tn(
                apercu.incomplets,
                '{n} dossier avec des notes manquantes. Une note absente compte pour 0.',
                '{n} dossiers avec des notes manquantes. Une note absente compte pour 0.'),
            icone: Icons.warning_amber_rounded,
            couleur: AppColors.amber,
          ),
        if (apercu.ambigues > 0) ...[
          const SizedBox(height: 8),
          BandeauInfo(
            tn(
                apercu.ambigues,
                '{n} ancienne note sans année n\'est pas comptée. L\'enseignant doit la ressaisir pour confirmer l\'année.',
                '{n} anciennes notes sans année ne sont pas comptées. L\'enseignant doit les ressaisir pour confirmer l\'année.'),
            icone: Icons.help_outline_rounded,
            couleur: AppColors.amber,
          ),
        ],
        const SizedBox(height: 18),
        TitreSection(t('Aperçu avant publication')),
        const SizedBox(height: 10),
        for (final (etudiant, r) in apercu.lignes) _ligne(etudiant, r),
      ],
    );
    // L'action reste visible : une promotion peut compter des centaines de
    // lignes.
    return Column(children: [
      Expanded(child: liste),
      Material(
        color: context.surfaceColor,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: margesPage(context, haut: 12).copyWith(bottom: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (envoi) ...[
                LinearProgressIndicator(
                  value: _avancement == 0 ? null : _avancement,
                  semanticsLabel: t('Publication en cours'),
                ),
                const SizedBox(height: 12),
              ],
              GradientButton(
                label: interrompue
                    ? t('Reprendre la publication')
                    : visible == 0
                        ? t('Publier les résultats')
                        : t('Rectifier les résultats'),
                icone:
                    interrompue ? Icons.replay_rounded : Icons.publish_rounded,
                gradient: AppColors.successGradient,
                chargement: envoi,
                onPressed: () => _publier(apercu, publication),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _ligne(UserModel etudiant, ResultatModel r) => Carte(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Avatar(etudiant.nomComplet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(etudiant.nomComplet,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: context.textPrimaryColor)),
                  Text(
                      [
                        t(r.mention),
                        t('{n} crédits', {'n': r.credits}),
                        if (r.lignes.any((l) => l['incomplete'] == true))
                          t('notes manquantes'),
                      ].join(' · '),
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondaryColor)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(moyenneTexte(r.moyenneGenerale, seuil: r.seuilSemestre),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontFeatures: chiffresAlignes,
                        color: context.textPrimaryColor)),
                const SizedBox(height: 3),
                Etiquette(t(r.statut), couleur: _couleur(r.statut)),
              ],
            ),
          ],
        ),
      );

  void _historique(String id) =>
      ouvrirPanneau<void>(context, (_) => _Historique(id, _cle));
}

/// Où en est la publication : rien, version visible, ou envoi interrompu.
class _EtatPublication extends StatelessWidget {
  final PublicationModel? publication;
  final int visible;
  final bool enCours;
  final VoidCallback? onHistorique;
  const _EtatPublication({
    required this.publication,
    required this.visible,
    required this.enCours,
    required this.onHistorique,
  });

  @override
  Widget build(BuildContext context) {
    final p = publication;
    final interrompue = (p?.interrompue ?? false) && !enCours;
    final (icone, couleur, texte) = interrompue
        ? (
            Icons.pending_rounded,
            AppColors.danger,
            t(
                'Publication inachevée, commencée par {nom} {date}. Les '
                'étudiants n\'en voient rien. Reprenez-la pour la terminer.',
                {
                  'nom': p!.auteurNom,
                  'date': p.debutAt == null ? '' : dateHeure(p.debutAt!),
                })
          )
        : visible == 0
            ? (
                Icons.visibility_off_rounded,
                context.accentFond,
                t('Rien n\'est encore publié pour ce semestre.')
              )
            : (
                Icons.verified_rounded,
                AppColors.success,
                p?.valideeAt == null
                    ? t('Version {n} visible des étudiants.', {'n': visible})
                    : t(
                        'Version {n} visible des étudiants, publiée par {nom} {date}.',
                        {
                            'n': visible,
                            'nom': p!.auteurNom,
                            'date': dateHeure(p.valideeAt!),
                          })
              );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BandeauInfo(texte, icone: icone, couleur: couleur),
        if (onHistorique != null)
          TextButton.icon(
            onPressed: onHistorique,
            icon: const Icon(Icons.history_rounded, size: 18),
            label: Text(t('Historique des versions')),
          ),
      ],
    );
  }
}

/// Confirme une publication. Une rectification exige un motif écrit.
/// Renvoie le motif (vide pour une première publication), ou `null`.
class _DialoguePublication extends StatefulWidget {
  final String titre, message, motifInitial;
  final bool motifRequis, danger;
  const _DialoguePublication({
    required this.titre,
    required this.message,
    required this.motifRequis,
    required this.motifInitial,
    required this.danger,
  });

  @override
  State<_DialoguePublication> createState() => _DialoguePublicationState();
}

class _DialoguePublicationState extends State<_DialoguePublication> {
  late final _motif = TextEditingController(text: widget.motifInitial);

  bool get _pret => !widget.motifRequis || _motif.text.trim().length >= 5;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.titre),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.message),
            if (widget.motifRequis) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _motif,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: t('Motif de la rectification'),
                  helperText: t('Conservé dans l\'historique'),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t('Annuler')),
          ),
          FilledButton(
            style: widget.danger
                ? FilledButton.styleFrom(backgroundColor: AppColors.dangerFonce)
                : null,
            onPressed:
                _pret ? () => Navigator.pop(context, _motif.text.trim()) : null,
            child: Text(widget.motifRequis ? t('Rectifier') : t('Publier')),
          ),
        ],
      );

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }
}

class _Historique extends ConsumerWidget {
  final String id;
  final CleApercu cle;
  const _Historique(this.id, this.cle);

  /// Document de jury : les résultats figés de cette version, sans rien
  /// recalculer ni décider. Les signatures restent à la main.
  Future<void> _procesVerbal(
      BuildContext bouton, WidgetRef ref, VersionPublication v) async {
    try {
      final etab = ref.read(etablissementProvider).valueOrNull?.nom ?? '';
      final logo = lireLogo(ref);
      final service = ref.read(publicationServiceProvider);
      final etudiants =
          await ref.read(etudiantsPromoProvider(cle.promo).future);
      final piece = pieceProcesVerbal(
        cle: cle,
        version: v,
        resultats: await service.resultatsVersion(id, v.version),
        etudiants: {for (final e in etudiants) e.uid: e},
        etablissement: etab,
      );
      if (bouton.mounted) await partagerPiece(bouton, piece, logo: logo);
    } catch (e) {
      if (bouton.mounted) {
        afficherMessage(bouton, messageErreur(e), erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: VueAsync(
          valeur: ref.watch(historiquePublicationProvider(id)),
          reessayer: () => ref.invalidate(historiquePublicationProvider(id)),
          contenu: (versions) => ListView(
            shrinkWrap: true,
            padding: margesPage(context, haut: 0),
            children: [
              TitreSection(t('Historique des versions')),
              const SizedBox(height: 12),
              for (final v in versions)
                Carte(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(t('Version {n}', {'n': v.version}),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimaryColor)),
                        ),
                        v.etat == EtatPublication.finale
                            ? Etiquette(t('Complète'),
                                couleur: AppColors.success)
                            : Etiquette(t('Inachevée'),
                                couleur: AppColors.danger),
                        if (v.etat == EtatPublication.finale)
                          Builder(
                            builder: (b) => IconButton(
                                tooltip: t('Procès-verbal (PDF)'),
                                onPressed: () => _procesVerbal(b, ref, v),
                                icon: const Icon(Icons.picture_as_pdf_rounded)),
                          ),
                      ]),
                      const SizedBox(height: 6),
                      for (final ligne in [
                        if (v.anterieure)
                          t('Publiée avant l\'historique : auteur et motif inconnus.')
                        else
                          t('Par {nom}', {'nom': v.auteurNom}),
                        if (v.date != null) dateHeure(v.date!),
                        tn(v.total, '{n} étudiant', '{n} étudiants'),
                        if (v.motif.isNotEmpty)
                          t('Motif : {motif}', {'motif': v.motif}),
                      ])
                        Text(ligne,
                            style: TextStyle(
                                fontSize: 13,
                                color: context.textSecondaryColor)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Procès-verbal des résultats d'une version publiée.
PieceImprimee pieceProcesVerbal({
  required CleApercu cle,
  required VersionPublication version,
  required List<ResultatModel> resultats,
  required Map<String, UserModel> etudiants,
  required String etablissement,
}) {
  int nombre(String statut) =>
      resultats.where((r) => r.statut == statut).length;
  final lignes = [
    for (final r in resultats)
      [
        etudiants[r.etudiantId]?.nomComplet ?? t('Ancien étudiant'),
        etudiants[r.etudiantId]?.matricule ?? '',
        moyenneTexte(r.moyenneGenerale, seuil: r.seuilSemestre),
        '${r.credits}',
        t(r.statut),
      ],
  ]..sort((a, b) => a.first.toLowerCase().compareTo(b.first.toLowerCase()));
  return PieceImprimee(
    titre: t('Procès-verbal des résultats'),
    numero: '${cle.promo.label} · ${cle.semestre} · ${cle.annee}',
    emetteurTitre: t('Établissement'),
    emetteur: [etablissement],
    destinataireTitre: t('Promotion'),
    destinataire: [cle.promo.label, t(Semestre.label(cle.semestre))],
    demonstration: AppConfig.emulateurs,
    reperes: [
      (t('Année universitaire'), cle.annee),
      (t('Version'), '${version.version}'),
      if (version.date != null) (t('Publié le'), dateHeure(version.date!)),
      (t('Par'), version.auteurNom),
      (t('Motif'), version.motif),
    ],
    colonnes: [
      t('Étudiant'), t('Matricule'), t('Moyenne'), t('Crédits'), //
      t('Décision'),
    ],
    lignes: lignes,
    totaux: [
      for (final s in const ['Admis', 'Rattrapage', 'Ajourné'])
        (t(s), '${nombre(s)}'),
    ],
    notes: [
      t('Résultats tels que publiés, selon le barème de l\'établissement. Ce document ne remplace pas la délibération du jury.'),
      t('Date et signatures du jury :'),
    ],
  );
}
