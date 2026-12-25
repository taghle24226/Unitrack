import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/accueil_providers.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/utils/dates.dart';

import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../models/calendrier_model.dart';
import '../../models/fiche.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import 'examens.dart';

/// Calendrier des examens et rattrapages de l'établissement.
class ExamensScreen extends ConsumerWidget {
  const ExamensScreen({super.key});

  /// « 2026-10-05 » et « 08:30 » sur l'horloge de l'établissement.
  static DateTime? _instant(
      CalendrierUniversitaire c, Object? jour, Object? h) {
    final j = DateTime.tryParse('${jour ?? ''}');
    final m =
        RegExp(r'^([01]?\d|2[0-3])[:h]([0-5]\d)$').firstMatch('$h'.trim());
    return j == null || m == null
        ? null
        : tz.TZDateTime(
            c.lieu, j.year, j.month, j.day, int.parse(m[1]!), int.parse(m[2]!));
  }

  /// Demande au serveur ce qui gêne, avant d'enregistrer. Un conflit se
  /// confirme ; un avertissement s'affiche seulement.
  Future<Map<String, Object?>?> _verifier(
      BuildContext context, WidgetRef ref, Map<String, Object?> d) async {
    final r = await appelerServeur(context, ref, 'examen.verifier', d);
    final conflits = Fiche.liste(r['conflits']);
    final avis = Fiche.liste(r['avertissements']);
    if (conflits.isEmpty && avis.isEmpty) return const {};
    if (!context.mounted) return null;
    final c = ref.read(calendrierProvider);
    final ok = await confirmer(context,
        titre: conflits.isEmpty
            ? t('À vérifier avant d\'enregistrer')
            : tn(conflits.length, '{n} conflit détecté',
                '{n} conflits détectés'),
        message: [
          for (final x in conflits.take(6)) '• ${texteConstat(x, c)}',
          if (conflits.length > 6)
            t('et {n} autres', {'n': conflits.length - 6}),
          if (conflits.isNotEmpty && avis.isNotEmpty) '\n${t('À vérifier')}',
          for (final x in avis) '• ${texteConstat(x, c)}',
        ].join('\n'),
        action: conflits.isEmpty
            ? t('Enregistrer')
            : t('Enregistrer malgré le conflit'),
        danger: conflits.isNotEmpty);
    return ok ? {'confirmer': conflits.isNotEmpty} : null;
  }

  Future<void> _saisir(BuildContext context, WidgetRef ref, Fiche? e) {
    final c = ref.read(calendrierProvider);
    final matieres =
        ref.read(toutesLesMatieresProvider).valueOrNull ?? const [];
    final salles = [
      for (final s in ref.read(structuresProvider).valueOrNull ?? const [])
        if (s.type == 'salle' && s.active) (s.nom as String, s.nom as String),
    ];
    final profs = [
      for (final p in ref.read(personnelProvider).valueOrNull ?? const [])
        if (p.role == UserRole.enseignant)
          (p.uid as String, p.nomComplet as String),
    ];
    final debut =
        e?.date('debut') == null ? null : c.aHeureLocale(e!.date('debut')!);
    return ouvrirFormulaire(
      context,
      titre: e == null ? t('Ajouter un examen') : e.texte('matiere'),
      champs: (v) => [
        ChampChoix('matiereId', t('Matière'),
            initiale: e?.texte('matiereId'),
            options: [
              for (final m in matieres)
                (m.id, '${m.nom} · ${m.promoId.replaceAll('_', ' ')}'),
            ]),
        ChampTexte('groupe', t('Groupe'),
            initiale: e?.texte('groupe') ?? '',
            requis: false,
            max: 40,
            aide: t('Vide pour toute la promotion.')),
        ChampChoix('session', t('Session'),
            initiale: e?.texte('session') ?? 'normale',
            options: [
              for (final s in ['normale', 'rattrapage']) (s, libelleSession(s)),
            ]),
        ChampDate('jour', t('Jour'),
            initiale:
                debut == null ? null : CalendrierUniversitaire.cleJour(debut)),
        ChampTexte('heure', t('Heure de début'),
            initiale: debut == null ? '' : heure(debut),
            max: 5,
            aide: t('Heure de l\'établissement, par exemple 08:30.')),
        ChampNombre('minutes', t('Durée en minutes'),
            initiale: e == null
                ? 120
                : e.date('fin')!.difference(e.date('debut')!).inMinutes,
            min: 15,
            max: 600),
        if (salles.isEmpty)
          ChampTexte('salle', t('Salle'),
              initiale: e?.texte('salle') ?? '', requis: false, max: 120)
        else
          ChampChoix('salle', t('Salle'),
              requis: false,
              initiale: e?.texte('salle'),
              options: [
                ...salles,
                if (e != null &&
                    e.texte('salle').isNotEmpty &&
                    !salles.any((s) => s.$1 == e.texte('salle')))
                  (e.texte('salle'), e.texte('salle')),
              ]),
        ChampChoix('surveillantId', t('Surveillant'),
            requis: false,
            initiale: e?.texte('surveillantId'),
            options: [
              ...profs,
              if (e != null &&
                  e.texte('surveillantId').isNotEmpty &&
                  !profs.any((p) => p.$1 == e.texte('surveillantId')))
                (e.texte('surveillantId'), e.texte('surveillant')),
            ]),
        if (e?.oui('visible') != true)
          ChampOui('visible', t('Visible des étudiants'),
              aide: t('Sinon, l\'examen reste un brouillon.')),
      ],
      bouton: t('Enregistrer'),
      action: 'examen.enregistrer',
      verifier: (context, d) => _verifier(context, ref, d),
      donnees: (v) => {
        if (e != null) 'id': e.id,
        'matiereId': v['matiereId'],
        'session': v['session'],
        'debut': _instant(c, v['jour'], v['heure'])?.toUtc().toIso8601String(),
        'minutes': v['minutes'],
        'salle': v['salle'] ?? '',
        'groupe': '${v['groupe'] ?? ''}'.trim(),
        'surveillantId': v['surveillantId'] ?? '',
        'visible': v['visible'] ?? false,
      },
      succes: t('Examen enregistré'),
    );
  }

  Future<void> _annuler(BuildContext context, WidgetRef ref, Fiche e) async {
    if (!await confirmer(context,
        titre: t('Annuler cet examen ?'),
        message: e.oui('visible')
            ? t('Il restera affiché « Annulé » chez les étudiants.')
            : t('Ce brouillon sera supprimé.'),
        action: t('Annuler l\'examen'),
        danger: true)) return;
    try {
      await appelerServeur(context, ref, 'examen.annuler', {'id': e.id});
      if (context.mounted) afficherMessage(context, t('Examen annulé'));
    } catch (x) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(x), erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examens = ref.watch(examensProvider);
    // Gardés ouverts : le formulaire les lit au moment de l'appui.
    ref.watch(toutesLesMatieresProvider);
    ref.watch(structuresProvider);
    ref.watch(personnelProvider);
    final maintenant = ref.watch(horlogeProvider)();
    bool passe(Fiche e) => e.date('fin')?.isBefore(maintenant) ?? false;
    return PageListe(
      titre: t('Examens'),
      accueil: AppRoutes.dashboardScolarite,
      actions: [
        BoutonExport(
          nom: 'examens',
          colonnes: [
            t('Matière'), t('Promotion'), t('Session'), t('Horaire'), //
            t('Salle'), t('Surveillant'),
          ],
          lignes: () => [
            for (final e in examens.valueOrNull ?? const <Fiche>[])
              if (!e.oui('annule'))
                [
                  e.texte('matiere'),
                  e.texte('promoId').replaceAll('_', ' '),
                  libelleSession(e.texte('session')),
                  horaireExamen(e, ref),
                  e.texte('salle'),
                  e.texte('surveillant'),
                ],
          ],
        ),
      ],
      boutonFlottant: FloatingActionButton.extended(
          onPressed: () => _saisir(context, ref, null),
          icon: const Icon(Icons.add_rounded),
          label: Text(t('Ajouter'))),
      body: VueAsync(
        valeur: examens,
        reessayer: () => ref.invalidate(examensProvider),
        contenu: (l) => ListeDonnees<Fiche>(
          cle: 'examens',
          // À venir d'abord, puis les examens passés, du plus récent au plus ancien.
          elements: [
            ...l.where((e) => !passe(e)),
            ...l.where(passe).toList().reversed,
          ],
          texte: (e) =>
              '${e.texte('matiere')} ${e.texte('salle')} ${e.texte('surveillant')}',
          filtres: [
            Filtre(
                'session',
                t('Session'),
                [
                  for (final s in ['normale', 'rattrapage'])
                    (s, libelleSession(s)),
                ],
                (e, v) => e.texte('session') == v),
            Filtre(
                'promo',
                t('Promotion'),
                [
                  for (final p in {for (final e in l) e.texte('promoId')})
                    (p, p.replaceAll('_', ' ')),
                ],
                (e, v) => e.texte('promoId') == v),
          ],
          vide: EtatVide(
              icone: Icons.edit_calendar_rounded,
              titre: t('Aucun examen prévu'),
              message: t(
                  'Ajoutez les sessions normales et de rattrapage de vos promotions.')),
          ligne: (context, e) {
            final fige = e.oui('annule') || passe(e);
            return Opacity(
              opacity: passe(e) ? 0.6 : 1,
              child: LigneExamen(
                e,
                avecPromo: true,
                onTap: fige ? null : () => _saisir(context, ref, e),
                action: fige
                    ? null
                    : IconButton(
                        tooltip: t('Annuler l\'examen'),
                        icon: Icon(Icons.event_busy_rounded,
                            color: context.encre(AppColors.danger)),
                        onPressed: () => _annuler(context, ref, e)),
              ),
            );
          },
        ),
      ),
    );
  }
}
