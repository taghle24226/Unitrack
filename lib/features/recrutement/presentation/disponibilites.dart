import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'champs_reseau.dart';
import 'commun.dart';

// Disponibilités d'un enseignant : saisie, destinataires et publication.

/// Champs communs au profil, à une disponibilité et à une offre.
List<Champ> champsEnseignement(Fiche f) => [
      ChampPlusieurs('niveaux', t('Niveaux'),
          requis: false,
          initiale: f.textes('niveaux'),
          options: [for (final n in niveauxCours) (n, libelleNiveau(n))]),
      ChampPlusieurs('modalites', t('Façon d\'enseigner'),
          requis: false,
          initiale: f.textes('modalites'),
          options: [for (final m in modalites) (m, libelleModalite(m))]),
      ChampPlusieurs('langues', t('Langues d\'enseignement'),
          requis: false,
          initiale: f.textes('langues'),
          options: [for (final l in languesCours) (l, libelleLangue(l))]),
      ChampTexte('ville', t('Ville'),
          requis: false, max: 80, initiale: f.texte('ville')),
    ];

List<String> lignesSaisies(Object? v) => [
      for (final x in '${v ?? ''}'.split(RegExp(r'[,\n]')))
        if (x.trim().isNotEmpty) x.trim(),
    ];

ChampChoix champFuseau(String valeur) =>
    ChampChoix('fuseau', t('Fuseau de ces horaires'),
        initiale: valeur,
        options: [
          for (final f in {valeur, ...fuseauxReseau}) (f, heureDe(f)),
        ]);

/// Vrai si l'établissement reçoit la fiche. Même règle que le serveur : ses
/// propres employeurs ne sont prévenus que s'ils sont choisis un par un.
bool recevra(Fiche e, Valeurs v) {
  final choisis = v['cible'] == 'choisis';
  return choisis
      ? ((v['institutions'] as Iterable?) ?? const []).contains(e.id)
      : !e.oui('chezMoi') &&
          !((v['exclus'] as Iterable?) ?? const []).contains(e.id);
}

/// Saisit une fiche, montre qui la recevra, puis demande l'accord pour publier.
Future<void> saisirDisponibilite(BuildContext context, WidgetRef ref,
    [Fiche? avant]) async {
  final profil = ref.read(profilReseauProvider).valueOrNull;
  if (profil == null) return;
  final reponse = await agir(context, ref, 'disponibilite.apercu', const {});
  if (reponse == null || !context.mounted) return;
  final etablissements = Fiche.liste(reponse['etablissements']);
  final base = avant ?? profil;
  final maintenant = ref.read(horlogeProvider)();
  final cle = nouvelleCle();
  final enregistre = await ouvrirFormulaire(
    context,
    titre: avant == null
        ? t('Proposer mes disponibilités')
        : t('Modifier ma disponibilité'),
    message: t(
        'Rien n\'est envoyé avant votre accord. Vos emplois du temps et les motifs de vos absences ne sont jamais montrés.'),
    champs: (v) => [
      champDisciplines(
          'disciplines', t('Disciplines'), base.textes('disciplines'),
          max: 8),
      ChampTexte('matieres', t('Matières'),
          requis: false,
          max: 400,
          initiale: base.textes('matieres').join(', '),
          aide: t('Séparées par des virgules.')),
      ...champsEnseignement(base),
      ChampDate('du', t('À partir du'),
          initiale: avant?.texte('du') ??
              CalendrierUniversitaire.cleJour(maintenant)),
      ChampDate('au', t('Jusqu\'au'), initiale: avant?.texte('au')),
      champPlages('plages', t('Mes créneaux libres'),
          avant?.fiches('plages').map((p) => p.donnees).toList() ?? const [],
          suggerer: () async => [
                for (final p in Fiche.liste((await appelerServeur(
                    context, ref, 'agenda.suggerer'))['plages']))
                  p.donnees,
              ]),
      champFuseau(base.texte('fuseau').isEmpty
          ? 'Africa/Nouakchott'
          : base.texte('fuseau')),
      champDates('exceptions', t('Jours où je ne suis pas libre'),
          avant?.textes('exceptions') ?? const []),
      ChampNombre('hebdo', t('Heures par semaine au plus'),
          requis: false,
          max: 60,
          initiale: base.entier('hebdoMax') == 0
              ? null
              : base.entier('hebdoMax') ~/ 60),
      ChampTexte('presentation', t('Présentation'),
          requis: false,
          lignes: 3,
          max: 600,
          initiale: base.texte('presentation')),
      ChampOui('masquerOrigine', t('Masquer mon établissement actuel'),
          initiale: avant?.oui('masquerOrigine') ?? true),
      ChampChoix('cible', t('Qui reçoit cette disponibilité'),
          initiale: avant?.texte('cible') ?? 'tous',
          options: [
            ('tous', t('Tous les autres établissements partenaires')),
            ('choisis', t('Seulement ceux que je choisis')),
          ]),
      if (v['cible'] == 'choisis')
        ChampPlusieurs('institutions', t('Établissements choisis'),
            initiale: avant?.textes('institutions') ?? const [],
            options: [
              for (final e in etablissements)
                (
                  e.id,
                  e.oui('chezMoi')
                      ? t('{nom} (j\'y enseigne)', {'nom': e.texte('nom')})
                      : e.texte('nom')
                ),
            ])
      else if (etablissements.any((e) => !e.oui('chezMoi')))
        ChampPlusieurs('exclus', t('Ne pas envoyer à'),
            requis: false,
            initiale: avant?.textes('exclus') ?? const [],
            options: [
              for (final e in etablissements)
                if (!e.oui('chezMoi')) (e.id, e.texte('nom')),
            ]),
    ],
    apercu: (context, v) => BandeauInfo(
        switch ([
          for (final e in etablissements)
            if (recevra(e, v)) e.texte('nom'),
        ]) {
          [] =>
            t('Aucun établissement ne la recevra pour le moment. Elle restera dans vos disponibilités.'),
          final noms =>
            t('Elle sera visible par : {noms}', {'noms': noms.join(', ')}),
        },
        icone: Icons.visibility_rounded),
    bouton: t('Continuer'),
    action: 'disponibilite.enregistrer',
    donnees: (v) => {
      if (avant != null) 'id': avant.id else 'cle': cle,
      'disciplines': v['disciplines'],
      'matieres': lignesSaisies(v['matieres']),
      for (final c in ['niveaux', 'modalites', 'langues', 'exceptions'])
        c: [...v[c]! as Iterable],
      'ville': v['ville'],
      'du': v['du'],
      'au': v['au'],
      'plages': v['plages'],
      'fuseau': v['fuseau'],
      'hebdoMax': ((v['hebdo'] as int?) ?? 0) * 60,
      'presentation': v['presentation'],
      'masquerOrigine': v['masquerOrigine'],
      'cible': v['cible'],
      'institutions': v['cible'] == 'choisis'
          ? [...v['institutions']! as Iterable]
          : const <String>[],
      'exclus': v['cible'] == 'choisis'
          ? const <String>[]
          : [...(v['exclus'] as Iterable?) ?? const <String>[]],
    },
  );
  final id = enregistre?['id'] ?? avant?.id;
  if (enregistre == null || id == null || !context.mounted) return;
  if (avant?.texte('statut') == 'publiee') {
    afficherMessage(context, t('Disponibilité mise à jour partout.'));
    return;
  }
  final fiche =
      await ref.read(depotReseauProvider).document('disponibilites/$id').first;
  if (fiche != null && context.mounted) await publierDispo(context, ref, fiche);
}

/// Dernier accord avant l'envoi : destinataires réels et date de fin.
Future<void> publierDispo(BuildContext context, WidgetRef ref, Fiche d) async {
  final r = await agir(context, ref, 'disponibilite.apercu', {
    'cible': d.texte('cible'),
    'institutions': d.textes('institutions'),
    'exclus': d.textes('exclus'),
  });
  if (r == null || !context.mounted) return;
  final prevenus = [
    for (final e in Fiche.liste(r['etablissements']))
      if (e.oui('prevenu')) e.texte('nom'),
  ];
  final maintenant = ref.read(horlogeProvider)();
  final deuxMois = maintenant.add(const Duration(days: 60));
  final fin = DateTime.tryParse(d.texte('au')) ?? deuxMois;
  await ouvrirFormulaire(
    context,
    titre: t('Publier cette disponibilité ?'),
    message: prevenus.isEmpty
        ? t('Aucun établissement partenaire n\'est concerné pour le moment. Ceux qui rejoindront le réseau ne seront pas prévenus d\'office.')
        : '${tn(prevenus.length, '{n} établissement sera prévenu :', '{n} établissements seront prévenus :')} '
            '${prevenus.join(', ')}.\n\n'
            '${t('Ils verront votre nom, vos disciplines, vos créneaux et votre présentation. Aucun CV n\'est joint.')}',
    champs: (_) => [
      ChampDate('expireLe', t('Retirer automatiquement le'),
          initiale: CalendrierUniversitaire.cleJour(
              fin.isBefore(deuxMois) ? fin : deuxMois),
          aide: t('Vous pourrez la renouveler en un geste.')),
    ],
    bouton: t('Publier'),
    action: 'disponibilite.statut',
    donnees: (v) => {
      'id': d.id,
      'statut': 'publiee',
      'expireLe': finDeJour('${v['expireLe']}', d.texte('fuseau')),
    },
    succes: t('Disponibilité publiée'),
  );
}

class CarteDisponibilite extends ConsumerWidget {
  final Fiche d;
  const CarteDisponibilite(this.d, {super.key});

  Future<void> _statut(
      BuildContext context, WidgetRef ref, String statut, String succes) async {
    if (statut == 'retiree' &&
        !await confirmer(context,
            titre: t('Retirer cette disponibilité ?'),
            message: t(
                'Elle disparaît chez tous les établissements. Vos discussions en cours restent ouvertes.'),
            action: t('Retirer'),
            danger: true)) {
      return;
    }
    if (context.mounted) {
      await agir(context, ref, 'disponibilite.statut',
          {'id': d.id, 'statut': statut}, succes);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expire = d.date('expireLe');
    final passee = d.texte('statut') == 'publiee' &&
        expire != null &&
        expire.isBefore(ref.watch(horlogeProvider)());
    final statut = passee ? 'expiree' : d.texte('statut');
    final libres = d.fiches('libres');
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(nomsDisciplines(d),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.textPrimaryColor)),
          ),
          const SizedBox(width: 8),
          Etiquette(libelleStatutDispo(statut), couleur: couleurStatut(statut)),
        ]),
        const SizedBox(height: 6),
        Text(
            libres.isEmpty
                ? t('Tous les créneaux sont pris.')
                : libres.map((s) => texteSegment(s.donnees, d)).join('\n'),
            style: TextStyle(
                fontSize: 13, height: 1.5, color: context.textPrimaryColor)),
        const SizedBox(height: 4),
        Text(
            [
              textePeriode(d.texte('du'), d.texte('au')),
              heureDe(d.texte('fuseau')),
              if (statut == 'publiee' && expire != null)
                t('retirée le {date}', {'date': jourInstant(expire)}),
            ].join(' · '),
            style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
        if (d.texte('motifPause') == 'affiliation') ...[
          const SizedBox(height: 8),
          BandeauInfo(t(
              'En pause car vous n\'êtes plus rattaché à un établissement. Vous pourrez la republier dès votre prochain rattachement.')),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (statut != 'publiee' && statut != 'retiree')
            BoutonAction(statut == 'expiree' ? t('Renouveler') : t('Publier'),
                () => publierDispo(context, ref, d),
                icone: Icons.send_rounded, principal: true),
          if (statut != 'retiree')
            BoutonAction(
                t('Modifier'), () => saisirDisponibilite(context, ref, d),
                icone: Icons.edit_rounded),
          if (statut == 'publiee')
            BoutonAction(
                t('Mettre en pause'),
                () => _statut(context, ref, 'pause',
                    t('Disponibilité en pause : plus personne ne la voit.')),
                icone: Icons.pause_rounded),
          if (statut == 'brouillon')
            BoutonAction(
                t('Supprimer'),
                () => agir(context, ref, 'disponibilite.supprimer',
                    {'id': d.id}, t('Brouillon supprimé')),
                icone: Icons.delete_outline_rounded,
                danger: true)
          else if (statut != 'retiree')
            BoutonAction(
                t('Retirer'),
                () => _statut(
                    context, ref, 'retiree', t('Disponibilité retirée')),
                icone: Icons.close_rounded,
                danger: true),
        ]),
      ]),
    );
  }
}

/// Onglet « Mes disponibilités ».
class OngletDisponibilites extends ConsumerWidget {
  const OngletDisponibilites({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListeOnglet(
        liste: ListeReseau.mesDisponibilites,
        cle: 'mes-disponibilites',
        texte: (d) => '${nomsDisciplines(d)} ${d.textes('matieres').join(' ')}',
        ligne: (_, d) => CarteDisponibilite(d),
        filtres: [
          Filtre(
              'statut',
              t('État'),
              [
                for (final s in [
                  'brouillon', 'publiee', 'pause', 'expiree', 'retiree', //
                ])
                  (s, libelleStatutDispo(s)),
              ],
              (d, v) => d.texte('statut') == v),
        ],
        entete: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BoutonAction(t('Proposer mes disponibilités'),
                () => saisirDisponibilite(context, ref),
                icone: Icons.add_rounded, principal: true),
          ),
          const SizedBox(height: 14),
        ],
        vide: EtatVide(
          icone: Icons.event_available_rounded,
          titre: t('Aucune disponibilité proposée'),
          message: t(
              'Indiquez vos heures libres : les établissements choisis pourront vous contacter.'),
        ),
      );
}
