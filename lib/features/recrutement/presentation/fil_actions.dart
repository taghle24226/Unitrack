import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'champs_reseau.dart';
import 'commun.dart';
import 'cvs.dart';

// Ce qu'on peut faire dans une discussion. Chaque envoi garde la même clé tant
// que le panneau est ouvert : un renvoi après une coupure ne crée rien de plus.

/// Propose des horaires précis. La précédente proposition est remplacée.
Future<void> proposerHoraires(
    BuildContext context, WidgetRef ref, Fiche fil, Fiche detail,
    {Fiche? base}) async {
  final o = base ?? detail.sous('offre');
  final cle = nouvelleCle();
  await ouvrirFormulaire(
    context,
    titre: t('Proposer des horaires'),
    message: t(
        'L\'autre personne devra accepter. Rien n\'est réservé avant les deux accords.'),
    champs: (v) => [
      ChampTexte('matiere', t('Matière'),
          max: 120,
          requis: false,
          initiale: o.texte('matiere').isEmpty
              ? fil.texte('titre')
              : o.texte('matiere')),
      ChampDate('du', t('À partir du'),
          initiale: o.texte('du').isEmpty ? null : o.texte('du')),
      ChampDate('au', t('Jusqu\'au'),
          initiale: o.texte('au').isEmpty ? null : o.texte('au')),
      champPlages('plages', t('Créneaux'),
          [for (final p in o.fiches('plages')) p.donnees],
          aide: heureDe(detail.texte('fuseau'))),
      champDates('exceptions', t('Dates sans cours'), o.textes('exceptions')),
      ChampChoix('modalite', t('Façon d\'enseigner'),
          initiale:
              o.texte('modalite').isEmpty ? 'presentiel' : o.texte('modalite'),
          options: [for (final m in modalites) (m, libelleModalite(m))]),
      if (v['modalite'] != 'distance')
        ChampTexte('lieu', t('Lieu'),
            requis: false, max: 160, initiale: o.texte('lieu')),
      ChampTexte('message', t('Message'), requis: false, lignes: 2, max: 600),
    ],
    bouton: t('Envoyer la proposition'),
    action: 'fil.proposer',
    donnees: (v) => {
      'filId': fil.id,
      'cle': cle,
      'du': v['du'],
      'au': v['au'],
      'plages': v['plages'],
      'exceptions': v['exceptions'],
      'matiere': v['matiere'],
      'modalite': v['modalite'],
      if (v['modalite'] != 'distance') 'lieu': v['lieu'] ?? '',
      'message': v['message'],
    },
    succes: t('Proposition envoyée'),
  );
}

/// Vérifie l'agenda, montre ce qui gêne, puis engage les deux parties.
Future<void> accepterProposition(
    BuildContext context, WidgetRef ref, Fiche fil, Fiche p, Cote cote) async {
  final r = await agir(
      context, ref, 'fil.verifier', {'filId': fil.id, 'propositionId': p.id});
  if (r == null || !context.mounted) return;
  final v = Fiche('', r);
  if (!v.oui('libre')) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Ce créneau n\'est pas libre')),
        content: SingleChildScrollView(
          child: Text(cote.recrute
              ? t('L\'enseignant n\'est plus disponible sur tout ce créneau. Proposez un autre horaire.')
              : [
                  t('Il chevauche, trajet compris :'),
                  for (final c in v.fiches('conflits'))
                    '• ${texteOccupation(c)}',
                  t('L\'établissement ne voit pas ce détail.'),
                ].join('\n')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t('Fermer'))),
        ],
      ),
    );
    return;
  }
  final ok = await confirmer(
    context,
    titre: t('Confirmer cette mission ?'),
    message: [
      '${textePeriode(p.texte('du'), p.texte('au'))}\n'
          '${[
        for (final x in p.fiches('plages')) textePlage(x.donnees)
      ].join('\n')}\n${heureDe(p.texte('fuseau'))}',
      if (v.oui('depasse'))
        t('Attention : vous dépasseriez le nombre d\'heures par semaine que vous vous êtes fixé.'),
      cote.recrute
          ? t('Le créneau sera réservé. Le contrat et l\'accès aux cours restent à valider par votre établissement.')
          : t('Le créneau sera réservé dans votre agenda. Le contrat se signe ensuite avec l\'établissement.'),
    ].join('\n\n'),
    action: t('Confirmer la mission'),
  );
  if (!ok || !context.mounted) return;
  final fait = await agir(
      context,
      ref,
      'fil.confirmer',
      {'filId': fil.id, 'propositionId': p.id, 'accepter': true},
      t('Mission confirmée'));
  final id = '${fait?['engagementId'] ?? ''}';
  if (id.isNotEmpty && context.mounted) {
    context.ouvrir(routeMission(cote, id));
  }
}

String natureTexte(String n) => switch (n) {
      'cours' => t('Cours'),
      'examen' => t('Examen'),
      'mission' => t('Mission'),
      _ => t('Indisponible'),
    };

String texteOccupation(Fiche c) => [
      natureTexte(c.texte('nature')),
      if (c.texte('libelle').isNotEmpty) c.texte('libelle'),
      if (c.texte('etablissement').isNotEmpty) c.texte('etablissement'),
      jourOu(c.date('debut')),
    ].join(' · ');

/// Jusqu'à trois créneaux au choix de l'autre personne.
Future<void> proposerEntretien(
    BuildContext context, WidgetRef ref, Fiche fil, Fiche detail) async {
  final cle = nouvelleCle();
  final lieu = lieuDe(detail.texte('fuseau'));
  final heures = [
    for (var m = 7 * 60; m < 21 * 60; m += 15)
      '${'${m ~/ 60}'.padLeft(2, '0')}:${'${m % 60}'.padLeft(2, '0')}',
  ];
  String? instant(Object? jour, Object? h) {
    if (jour == null || h == null) return null;
    final j = DateTime.parse('$jour');
    final [hh, mm] = '$h'.split(':').map(int.parse).toList();
    return tz.TZDateTime(lieu, j.year, j.month, j.day, hh, mm)
        .toUtc()
        .toIso8601String();
  }

  await ouvrirFormulaire(
    context,
    titre: t('Proposer un entretien'),
    message: heureDe(detail.texte('fuseau')),
    champs: (v) => [
      for (var i = 1; i <= 3; i++)
        if (i == 1 || v['jour${i - 1}'] != null) ...[
          ChampDate('jour$i', t('Date {n}', {'n': i}), requis: i == 1),
          if (v['jour$i'] != null)
            ChampChoix('heure$i', t('Heure {n}', {'n': i}),
                initiale: '10:00',
                options: [for (final h in heures) (h, valeurLtr(h))]),
        ],
      ChampNombre('minutes', t('Durée en minutes'),
          initiale: 30, min: 10, max: 240),
      ChampTexte('lieu', t('Lieu'), requis: false, max: 160),
      ChampTexte('lien', t('Lien de réunion'),
          requis: false, max: 300, aide: t('Il doit commencer par https://.')),
      ChampTexte('message', t('Message'), requis: false, lignes: 2, max: 600),
    ],
    bouton: t('Proposer l\'entretien'),
    action: 'fil.entretien',
    donnees: (v) => {
      'filId': fil.id,
      'cle': cle,
      'creneaux': [
        for (var i = 1; i <= 3; i++)
          if (instant(v['jour$i'], v['heure$i']) case final d?)
            {'debut': d, 'minutes': v['minutes']},
      ],
      'lieu': v['lieu'],
      'lien': '${v['lien'] ?? ''}'.trim(),
      'message': v['message'],
    },
    succes: t('Entretien proposé'),
  );
}

/// Choisit une version du CV, montre le destinataire, puis demande l'accord.
Future<void> partagerCv(BuildContext context, WidgetRef ref, Fiche fil) async {
  final liste = await ref.read(listeReseauProvider(ListeReseau.mesCvs).future);
  if (!context.mounted) return;
  final sains = [
    for (final c in liste.elements)
      if (c.texte('statut') == 'sain') c,
  ]..sort((a, b) => b.entier('version').compareTo(a.entier('version')));
  if (sains.isEmpty) {
    if (await confirmer(context,
            titre: t('Aucun CV prêt à envoyer'),
            message: liste.elements.isEmpty
                ? t('Ajoutez d\'abord un CV en PDF. Il est vérifié avant tout envoi.')
                : t('Votre CV est encore en cours de vérification. Il ne peut pas être envoyé avant.'),
            action: t('Ouvrir mes CV')) &&
        context.mounted) {
      context.ouvrir('${AppRoutes.opportunites}/cv');
    }
    return;
  }
  await ouvrirFormulaire(
    context,
    titre: t('Envoyer un CV'),
    message: t(
        'Destinataire : {nom}. Seuls ses recruteurs qui suivent cette discussion pourront l\'ouvrir. Vous pourrez retirer l\'accès, mais pas effacer une copie déjà enregistrée.',
        {'nom': fil.texte('etablissement')}),
    champs: (_) => [
      ChampChoix('cvId', t('Version du CV'),
          initiale: sains.first.id,
          options: [for (final c in sains) (c.id, titreCv(c))]),
      ChampOui(
          'confirme',
          t('J\'accepte d\'envoyer ce CV à {nom}',
              {'nom': fil.texte('etablissement')})),
    ],
    bouton: t('Envoyer le CV'),
    action: 'cv.partager',
    donnees: (v) =>
        {'cvId': v['cvId'], 'filId': fil.id, 'confirme': v['confirme']},
    succes: t('CV envoyé'),
  );
}

/// Ouvre un CV avec une adresse de cinq minutes, droits relus à chaque fois.
Future<void> ouvrirCv(BuildContext context, WidgetRef ref,
    {String? cvId, String? partageId}) {
  final serveur = ref.read(backendProvider);
  return ouvrirLien(context, () async {
    final r = await appelerServeur(context, ref, 'cv.ouvrir', {
      if (cvId != null) 'cvId': cvId,
      if (partageId != null) 'partageId': partageId,
    });
    return serveur.lien('${r['billet']}');
  });
}

Future<void> cloreEchange(
    BuildContext context, WidgetRef ref, Fiche fil, Cote cote) async {
  await ouvrirFormulaire(
    context,
    titre: cote.recrute
        ? t('Ne pas retenir cette candidature ?')
        : t('Retirer ma candidature ?'),
    message: cote.recrute
        ? t('La discussion se ferme et l\'accès au CV prend fin. Cette décision est la vôtre : rien n\'est automatique.')
        : t('La discussion se ferme et l\'accès à votre CV prend fin.'),
    champs: (_) => [
      ChampTexte('message', t('Message'), requis: false, lignes: 3, max: 1000),
    ],
    bouton: cote.recrute ? t('Ne pas retenir') : t('Retirer'),
    danger: true,
    action: 'fil.etat',
    donnees: (v) => {
      'filId': fil.id,
      'etat': cote.recrute ? 'refusee' : 'retiree',
      'message': v['message'],
    },
  );
}

Future<void> bloquerEchange(
    BuildContext context, WidgetRef ref, Fiche fil, bool bloquer) async {
  if (bloquer &&
      !await confirmer(context,
          titre: t('Bloquer ce contact ?'),
          message: t(
              'Il ne pourra plus vous écrire ni ouvrir vos documents. Il n\'est pas prévenu.'),
          action: t('Bloquer'),
          danger: true)) {
    return;
  }
  if (context.mounted) {
    await agir(
        context,
        ref,
        'fil.bloquer',
        {'filId': fil.id, 'bloquer': bloquer},
        bloquer ? t('Contact bloqué') : t('Contact débloqué'));
  }
}

Future<void> signalerEchange(BuildContext context, Fiche fil) =>
    ouvrirFormulaire(
      context,
      titre: t('Signaler cet échange'),
      message: t(
          'L\'équipe UniTrack reçoit le motif et le nom de l\'établissement, pas vos messages.'),
      champs: (_) => [
        ChampChoix('motif', t('Motif'), options: [
          for (final m in [
            'harcelement', 'faux-profil', 'demande-argent', 'autre', //
          ])
            (m, libelleMotifSignalement(m)),
        ]),
      ],
      bouton: t('Signaler'),
      danger: true,
      action: 'fil.signaler',
      donnees: (v) => {'filId': fil.id, 'motif': v['motif']},
      succes: t('Signalement envoyé'),
    );

Future<void> noteInterne(
    BuildContext context, WidgetRef ref, Fiche fil, Fiche detail) async {
  await ouvrirFormulaire(
    context,
    titre: t('Compte rendu interne'),
    message:
        t('Lu par les recruteurs de cet échange, jamais par l\'enseignant.'),
    champs: (_) => [
      ChampTexte('texte', t('Compte rendu'),
          requis: false,
          lignes: 6,
          max: 5000,
          initiale: detail.texte('compteRendu')),
    ],
    bouton: t('Enregistrer'),
    action: 'fil.compteRendu',
    donnees: (v) => {'filId': fil.id, 'texte': v['texte']},
    succes: t('Compte rendu enregistré'),
  );
  ref.invalidate(detailFilProvider(fil.id));
}
