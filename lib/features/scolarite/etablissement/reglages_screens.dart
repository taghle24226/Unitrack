import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/listes/liste_serveur.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/logo.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/fiche.dart';
import '../../../services/auth_service.dart';
import '../../plateforme/clients_screen.dart'
    show CarteContrat, JaugeQuota, LigneJournal;
import '../../public/suivi_screen.dart';
import '../../recrutement/presentation/recrutement_screen.dart'
    show activerRecrutement;
import '../dossiers/dossiers.dart';

/// Fuseaux proposés. Un autre, déjà réglé, reste dans la liste.
const fuseauxProposes = [
  'Africa/Nouakchott', 'Africa/Algiers', 'Africa/Tunis', //
  'Africa/Casablanca', 'Africa/Dakar', 'Africa/Bamako', 'Africa/Abidjan',
  'Africa/Niamey', 'Europe/Paris', 'UTC',
];

/// Réglages de l'établissement : langue, accès, calendrier, jours fériés.
class ParametresScreen extends ConsumerWidget {
  const ParametresScreen({super.key});

  /// Le serveur reçoit toujours le réglage complet : seule la partie modifiée
  /// change.
  static Map<String, Object?> _reglages(Etablissement e,
          {Map<String, Object?> general = const {},
          Map<String, Object?> calendrier = const {}}) =>
      {
        'langue': e.langue,
        'ville': e.ville,
        'inscriptionEtudiants': e.inscriptionEtudiants,
        ...general,
        'calendrier': {...e.calendrier.toMap(), ...calendrier},
      };

  Future<void> _general(BuildContext context, Etablissement e) =>
      ouvrirFormulaire(
        context,
        titre: t('Réglages généraux'),
        champs: (_) => [
          ChampChoix('langue', t('Langue par défaut'),
              initiale: e.langue,
              options: [
                ('fr', 'Français'),
                ('ar', 'العربية'),
                ('en', 'English')
              ]),
          ChampTexte('ville', t('Ville'),
              initiale: e.ville, requis: false, max: 80),
          ChampChoix('fuseau', t('Fuseau horaire'),
              initiale: e.calendrier.fuseau,
              options: [
                for (final f in {...fuseauxProposes, e.calendrier.fuseau})
                  (f, f),
              ]),
          ChampChoix('inscriptionEtudiants', t('Arrivée des étudiants'),
              initiale: e.inscriptionEtudiants,
              options: [
                ('validation', t('La scolarité valide chaque demande')),
                ('directe', t('Le code ouvre l\'accès directement')),
              ]),
        ],
        bouton: t('Enregistrer'),
        action: 'parametres.enregistrer',
        donnees: (v) => _reglages(e, general: {
          'langue': v['langue'],
          'ville': v['ville'],
          'inscriptionEtudiants': v['inscriptionEtudiants'],
        }, calendrier: {
          'fuseau': v['fuseau'],
        }),
        succes: t('Réglages enregistrés'),
      );

  Future<void> _calendrier(BuildContext context, Etablissement e) {
    final c = e.calendrier;
    // Seuls le jour et le mois comptent : l'année sert au sélecteur.
    String date(String mj) => '${DateTime.now().year}-$mj';
    String mj(Object? v) => '$v'.substring(5);
    const max = 4;
    return ouvrirFormulaire(
      context,
      titre: t('Calendrier universitaire'),
      message: t(
          'Seuls le jour et le mois des dates sont retenus. Laissez un code vide pour retirer un semestre.'),
      champs: (v) => [
        ChampPlusieurs('jours', t('Jours de cours'), initiale: [
          for (final j in c.joursOuvres) '$j'
        ], options: [
          for (var j = 0; j < 7; j++) ('$j', nomJour(j)),
        ]),
        ChampDate('debutAnnee', t('Début de l\'année'),
            initiale: date(c.debutAnnee)),
        ChampNombre('trajet', t('Trajet entre deux campus, en minutes'),
            initiale: c.trajetMinutes,
            max: 240,
            aide: t(
                'Sert à signaler un surveillant qui n\'aurait pas le temps d\'arriver. 0 pour ne rien signaler.')),
        for (var i = 0; i < max; i++) ...[
          ChampTexte('code$i', t('Période {n}', {'n': i + 1}),
              initiale: i < c.semestres.length ? c.semestres[i].code : '',
              requis: i == 0,
              max: 6,
              code: true),
          if ('${v['code$i'] ?? (i < c.semestres.length ? c.semestres[i].code : '')}'
              .trim()
              .isNotEmpty) ...[
            ChampDate('debut$i', t('Début de la période'),
                initiale:
                    i < c.semestres.length ? date(c.semestres[i].debut) : null),
            ChampDate('fin$i', t('Fin de la période'),
                initiale:
                    i < c.semestres.length ? date(c.semestres[i].fin) : null),
          ],
        ],
      ],
      bouton: t('Enregistrer'),
      action: 'parametres.enregistrer',
      donnees: (v) => _reglages(e, calendrier: {
        'joursOuvres': [
          for (final j in v['jours']! as Set<String>) int.parse(j),
        ]..sort(),
        'debutAnnee': mj(v['debutAnnee']),
        'trajetMinutes': v['trajet'] ?? 0,
        'semestres': [
          for (var i = 0; i < max; i++)
            if ('${v['code$i'] ?? ''}'.trim().isNotEmpty)
              {
                'code': '${v['code$i']}'.trim().toUpperCase(),
                'debut': mj(v['debut$i']),
                'fin': mj(v['fin$i']),
              },
        ],
      }),
      succes: t('Calendrier enregistré'),
    );
  }

  Future<void> _changerLogo(BuildContext context, WidgetRef ref) async {
    final choix = await choisirFichier(context);
    if (choix == null || !context.mounted) return;
    final String png;
    try {
      png = await preparerLogo(choix.octets);
    } catch (_) {
      if (context.mounted) {
        afficherMessage(context, t('Choisissez une image PNG ou JPEG.'),
            erreur: true);
      }
      return;
    }
    if (context.mounted) await _enregistrerLogo(context, ref, png);
  }

  Future<void> _enregistrerLogo(
      BuildContext context, WidgetRef ref, String png) async {
    try {
      await appelerServeur(context, ref, 'parametres.logo', {'png': png});
      if (context.mounted) {
        afficherMessage(
            context, png.isEmpty ? t('Logo retiré') : t('Logo enregistré'));
      }
    } catch (x) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(x), erreur: true);
      }
    }
  }

  static List<Map<String, String>> _feries(CalendrierUniversitaire c,
          {String? sans, Map<String, String>? plus}) =>
      [
        for (final f in c.feries.entries)
          if (f.key != sans && f.key != plus?['date'])
            {'date': f.key, 'nom': f.value},
        if (plus != null) plus,
      ];

  Future<void> _retirer(BuildContext context, WidgetRef ref, Etablissement e,
      Map<String, Object?> calendrier) async {
    try {
      await appelerServeur(context, ref, 'parametres.enregistrer',
          _reglages(e, calendrier: calendrier));
    } catch (x) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(x), erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageListe(
        titre: t('Réglages'),
        accueil: AppRoutes.dashboardScolarite,
        body: VueAsync(
          valeur: ref.watch(etablissementProvider),
          contenu: (e) => e == null
              ? const SizedBox.shrink()
              : ListView(
                  padding: margesPage(context, sousBarre: true),
                  children: _sections(context, ref, e)),
        ),
      );

  List<Widget> _sections(BuildContext context, WidgetRef ref, Etablissement e) {
    final c = e.calendrier;
    final feries = c.feries.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final journal = ref.watch(recents('journal')).valueOrNull?.fiches;
    return [
      CarteInfos(
        titre: e.nom,
        lignes: [
          (
            t('Langue par défaut'),
            const {
                  'fr': 'Français',
                  'ar': 'العربية',
                  'en': 'English'
                }[e.langue] ??
                ''
          ),
          (t('Ville'), e.ville),
          (t('Fuseau horaire'), c.fuseau),
          (t('Devise'), e.devise),
          (
            t('Arrivée des étudiants'),
            e.inscriptionEtudiants == 'directe'
                ? t('Le code ouvre l\'accès directement')
                : t('La scolarité valide chaque demande')
          ),
        ],
        actions: [
          FilledButton(
              onPressed: () => _general(context, e),
              child: Text(t('Modifier'))),
          OutlinedButton(
              onPressed: () => context.ouvrir(AppRoutes.demarrage),
              child: Text(t('Guide de démarrage'))),
        ],
      ),
      const SizedBox(height: 14),
      CarteInfos(
        titre: t('Logo'),
        lignes: [
          (
            t('Utilisation'),
            t('Menu, choix de l\'établissement et documents PDF.')
          ),
        ],
        actions: [
          LogoEtablissement(e.id, taille: 48),
          FilledButton(
              onPressed: () => _changerLogo(context, ref),
              child: Text(t('Choisir une image'))),
          if (ref.watch(logoProvider(e.id)).valueOrNull != null)
            OutlinedButton(
                onPressed: () => _enregistrerLogo(context, ref, ''),
                child: Text(t('Retirer'))),
        ],
      ),
      const SizedBox(height: 14),
      CarteInfos(
        titre: t('Recrutement de vacataires'),
        lignes: [
          (t('État'), e.recrutement ? t('Activé') : t('Désactivé')),
          (
            t('Utilité'),
            t('Publier des offres et recevoir les disponibilités d\'enseignants d\'autres établissements.')
          ),
        ],
        actions: [
          if (e.recrutement) ...[
            FilledButton(
                onPressed: () => context.ouvrir(AppRoutes.recrutement),
                child: Text(t('Ouvrir'))),
            OutlinedButton(
                onPressed: () => activerRecrutement(context, ref, false),
                child: Text(t('Arrêter'))),
          ] else
            FilledButton(
                onPressed: () => activerRecrutement(context, ref, true),
                child: Text(t('Activer'))),
        ],
      ),
      const SizedBox(height: 14),
      CarteInfos(
        titre: t('Calendrier universitaire'),
        lignes: [
          (
            t('Jours de cours'),
            [
              for (final j in c.joursOuvres.toList()..sort()) nomJour(j),
            ].join(', ')
          ),
          (t('Début de l\'année'), _jourMois(c.debutAnnee)),
          for (final s in c.semestres)
            (
              s.code,
              t('du {debut} au {fin}',
                  {'debut': _jourMois(s.debut), 'fin': _jourMois(s.fin)})
            ),
        ],
        actions: [
          FilledButton(
              onPressed: () => _calendrier(context, e),
              child: Text(t('Modifier'))),
        ],
      ),
      const SizedBox(height: 14),
      Carte(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreSection(t('Jours fériés'),
                action: TextButton(
                  onPressed: () => ouvrirFormulaire(
                    context,
                    titre: t('Ajouter un jour férié'),
                    champs: (_) => [
                      ChampDate('date', t('Date')),
                      ChampTexte('nom', t('Nom'), max: 80),
                    ],
                    bouton: t('Ajouter'),
                    action: 'parametres.enregistrer',
                    donnees: (v) => _reglages(e, calendrier: {
                      'feries': _feries(c,
                          plus: {'date': '${v['date']}', 'nom': '${v['nom']}'}),
                    }),
                    succes: t('Jour férié ajouté'),
                  ),
                  child: Text(t('Ajouter')),
                )),
            if (feries.isEmpty)
              Text(t('Aucun. Les dates dépendent de votre pays et de l\'année : ajoutez-les vous-même.'),
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor)),
            for (final f in feries)
              Row(children: [
                Expanded(
                    child: Text(
                        '${dateCourte(DateTime.parse(f.key))} · ${f.value}',
                        style: TextStyle(color: context.textPrimaryColor))),
                IconButton(
                  tooltip: t('Retirer'),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => _retirer(
                      context, ref, e, {'feries': _feries(c, sans: f.key)}),
                ),
              ]),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Carte(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreSection(t('Suspension des cours'),
                action: TextButton(
                  onPressed: () => ouvrirFormulaire(
                    context,
                    titre: t('Suspendre les cours'),
                    message: t(
                        'Les cours hebdomadaires disparaissent de l\'accueil, des rappels et des agendas exportés pendant la période. Les examens et les séances à date unique ont toujours lieu.'),
                    champs: (_) => [
                      ChampTexte('nom', t('Motif'), max: 80),
                      ChampDate('du', t('Premier jour')),
                      ChampDate('au', t('Dernier jour')),
                    ],
                    bouton: t('Suspendre'),
                    action: 'parametres.enregistrer',
                    donnees: (v) => _reglages(e, calendrier: {
                      'suspensions': [
                        for (final s in c.suspensions) s.toMap(),
                        {'du': v['du'], 'au': v['au'], 'nom': v['nom']},
                      ],
                    }),
                    succes: t('Période enregistrée'),
                  ),
                  child: Text(t('Ajouter')),
                )),
            if (c.suspensions.isEmpty)
              Text(t('Aucune. Ajoutez vos périodes d\'examens si les cours s\'y arrêtent.'),
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor)),
            for (final s in c.suspensions)
              Row(children: [
                Expanded(
                    child: Text(
                        '${s.nom} · ${t('du {debut} au {fin}', {
                              'debut': dateCourte(DateTime.parse(s.du)),
                              'fin': dateCourte(DateTime.parse(s.au))
                            })}',
                        style: TextStyle(color: context.textPrimaryColor))),
                IconButton(
                  tooltip: t('Retirer'),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => _retirer(context, ref, e, {
                    'suspensions': [
                      for (final x in c.suspensions)
                        if (x != s) x.toMap(),
                    ],
                  }),
                ),
              ]),
          ],
        ),
      ),
      if (e.modules.contains('finances')) ...[
        const SizedBox(height: 14),
        CarteInfos(
          titre: t('Frais de scolarité'),
          lignes: [
            (t('Module'), e.fraisActifs ? t('Activé') : t('Désactivé')),
            (
              t('Fonctionnement'),
              t('Suivi interne de ce que votre établissement encaisse. Les étudiants n\'y paient rien en ligne et UniTrack n\'en perçoit rien.')
            ),
          ],
          actions: [
            OutlinedButton(
              onPressed: () => ouvrirFormulaire(
                context,
                titre: e.fraisActifs
                    ? t('Désactiver le module ?')
                    : t('Activer le module ?'),
                message: e.fraisActifs
                    ? t('Les données sont conservées et masquées.')
                    : t('Les étudiants verront leur échéancier et leurs reçus.'),
                champs: (_) => const [],
                bouton: e.fraisActifs ? t('Désactiver') : t('Activer'),
                action: 'parametres.frais',
                donnees: (_) => {'actif': !e.fraisActifs},
                succes: t('Réglage enregistré'),
              ),
              child: Text(e.fraisActifs ? t('Désactiver') : t('Activer')),
            ),
          ],
        ),
      ],
      if (journal != null && journal.isNotEmpty) ...[
        const SizedBox(height: 24),
        TitreSection(t('Dernières opérations')),
        const SizedBox(height: 10),
        for (final j in journal.take(20)) ...[
          LigneJournal(j),
          const SizedBox(height: 8),
        ],
      ],
    ];
  }

  static String _jourMois(String mj) {
    final p = mj.split('-').map(int.parse).toList();
    return jourMois(DateTime(2000, p[0], p[1]));
  }
}

/// Étapes de mise en route, cochées d'après les données réelles.
final demarrageProvider =
    Provider.autoDispose<List<({String titre, String route, bool fait})>>(
        (ref) {
  final structures = ref.watch(structuresProvider).valueOrNull ?? const [];
  final filieres = ref.watch(filieresProvider).valueOrNull ?? const [];
  final personnel = ref.watch(personnelProvider).valueOrNull ?? const [];
  final etudiants =
      ref.watch(dossierEtabProvider('compteurs/effectifs')).valueOrNull;
  final matieres = ref.watch(toutesLesMatieresProvider).valueOrNull ?? const [];
  final classes =
      ref.watch(premiersDossiers(RequeteListe('classes'), 1)).valueOrNull ??
          const [];
  final edts = ref.watch(tousLesEdtProvider).valueOrNull ?? const [];
  final feries = ref.watch(calendrierProvider).feries;
  return [
    (
      titre: t('Vérifier le calendrier et les jours fériés'),
      route: AppRoutes.parametres,
      fait: feries.isNotEmpty
    ),
    (
      titre: t('Nommer vos campus'),
      route: '${AppRoutes.structure}?vue=campus',
      fait: structures.any((s) => s.type == 'campus')
    ),
    (
      titre: t('Ouvrir vos formations'),
      route: AppRoutes.structure,
      fait: filieres.isNotEmpty
    ),
    (
      titre: t('Inviter votre équipe'),
      route: AppRoutes.utilisateurs,
      fait: personnel.length > 1
    ),
    (
      titre: t('Créer les modules et les matières'),
      route: AppRoutes.credits,
      fait: matieres.isNotEmpty
    ),
    (
      titre: t('Importer vos étudiants'),
      route: '${AppRoutes.etudiantsScolarite}/import',
      fait: (etudiants?.entier('etudiants') ?? 0) > 0
    ),
    (
      titre: t('Ouvrir une classe'),
      route: AppRoutes.classesScolarite,
      fait: classes.isNotEmpty
    ),
    (
      titre: t('Publier un premier planning'),
      route: AppRoutes.publierEdt,
      fait: edts.isNotEmpty
    ),
  ];
});

class DemarrageScreen extends ConsumerWidget {
  const DemarrageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etapes = ref.watch(demarrageProvider);
    final faites = etapes.where((e) => e.fait).length;
    return PageListe(
      titre: t('Guide de démarrage'),
      accueil: AppRoutes.dashboardScolarite,
      body: ListView(
        padding: margesPage(context, sousBarre: true),
        children: [
          Text(
              t('{n} étapes faites sur {total}',
                  {'n': faites, 'total': etapes.length}),
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: faites / etapes.length, minHeight: 8),
          ),
          const SizedBox(height: 20),
          for (final e in etapes) ...[
            LigneDonnee(
              icone: e.fait
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              titre: e.titre,
              detail: e.fait ? t('Fait') : t('À faire'),
              onTap: () => context.ouvrir(e.route),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

// ── Abonnement ───────────────────────────────────────────────────────────────

final _abonnementProvider = FutureProvider.autoDispose<Fiche>((ref) async {
  // Un changement d'accès (paiement validé, renouvellement) relit la page.
  ref.watch(etablissementProvider.select((e) => e.valueOrNull?.acces));
  final id = ref.watch(institutionIdProvider);
  return Fiche.reponse(await ref
      .watch(backendProvider)
      .appeler('abonnement.consulter', {'institutionId': id}));
});

/// Contrat et factures de l'établissement. Réservé à ses responsables.
class AbonnementScreen extends ConsumerWidget {
  const AbonnementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageListe(
        titre: t('Abonnement'),
        accueil: AppRoutes.dashboardScolarite,
        actions: [
          IconButton(
              tooltip: t('Actualiser'),
              onPressed: () => ref.invalidate(_abonnementProvider),
              icon: const Icon(Icons.refresh_rounded)),
        ],
        body: VueAsync(
          valeur: ref.watch(_abonnementProvider),
          reessayer: () => ref.invalidate(_abonnementProvider),
          contenu: (a) {
            final contrat = a.sous('contrat');
            final paiements = a.fiches('paiements');
            final factures = a.fiches('factures');
            return ListView(
              padding: margesPage(context, sousBarre: true),
              children: [
                BandeauInfo(t(
                    'Cette page n\'est visible que des responsables de l\'établissement. Vos données sont conservées, même en cas de retard.')),
                const SizedBox(height: 14),
                CarteContrat(contrat, gere: false),
                const SizedBox(height: 14),
                Carte(
                    child: JaugeQuota(t('Étudiants'), a.entier('etudiants'),
                        contrat.entierOuNul('quotas.etudiants'))),
                const SizedBox(height: 14),
                if (factures.isEmpty)
                  EtatVide(
                      icone: Icons.receipt_long_rounded,
                      titre: t('Aucune facture')),
                for (final f in factures) ...[
                  CarteFactureClient(f, paiements: [
                    for (final p in paiements)
                      if (p.texte('factureId') == f.id) p,
                  ], payer: () async {
                    final r = await declarerVirement(context, f,
                        action: 'abonnement.payer', acces: const {});
                    if (r != null) ref.invalidate(_abonnementProvider);
                  }),
                  const SizedBox(height: 14),
                ],
              ],
            );
          },
        ),
      );
}

// ── Export ───────────────────────────────────────────────────────────────────

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  String? _enCours;

  static List<(String, String, IconData)> _collections() => [
        ('inscriptions', t('Étudiants'), Icons.school_rounded),
        ('notes', t('Notes'), Icons.grade_rounded),
        ('absences', t('Absences'), Icons.event_busy_rounded),
        ('resultats', t('Résultats publiés'), Icons.workspace_premium_rounded),
        ('matieres', t('Matières'), Icons.menu_book_rounded),
        ('classes', t('Classes'), Icons.groups_rounded),
      ];

  Future<void> _exporter(BuildContext bouton, String collection) async {
    setState(() => _enCours = collection);
    try {
      final lignes = <Fiche>[];
      String? apres;
      do {
        final r =
            Fiche.reponse(await appelerServeur(context, ref, 'export.lire', {
          'collection': collection,
          if (apres != null) 'apres': apres,
        }));
        lignes.addAll(r.fiches('lignes'));
        apres = r.texte('suite').isEmpty ? null : r.texte('suite');
      } while (apres != null && mounted);
      final colonnes = <String>{
        'id',
        for (final l in lignes) ...l.donnees.keys,
      }.toList();
      if (bouton.mounted) {
        await partagerCsv(bouton, collection, colonnes, [
          for (final l in lignes)
            [
              for (final c in colonnes)
                switch (l.champ(c)) {
                  final List v => v.join(' | '),
                  final Map v => '$v',
                  final v => v,
                },
            ],
        ]);
      }
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) => PageListe(
        titre: t('Exporter'),
        accueil: AppRoutes.dashboardScolarite,
        body: ListView(
          padding: margesPage(context, sousBarre: true),
          children: [
            Text(t('Fichiers CSV complets, lisibles dans un tableur. Vos données vous appartiennent : l\'export reste possible en lecture seule.'),
                style:
                    TextStyle(height: 1.45, color: context.textSecondaryColor)),
            const SizedBox(height: 16),
            for (final (c, nom, icone) in _collections()) ...[
              LigneDonnee(
                icone: icone,
                titre: nom,
                action: Builder(
                  builder: (b) => _enCours == c
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : IconButton(
                          tooltip: t('Exporter en CSV'),
                          onPressed:
                              _enCours == null ? () => _exporter(b, c) : null,
                          icon: const Icon(Icons.download_rounded)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      );
}
