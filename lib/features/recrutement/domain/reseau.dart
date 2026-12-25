import 'dart:math';

import 'package:timezone/timezone.dart' as tz;

import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../models/calendrier_model.dart';
import '../../../models/fiche.dart';

// Règles et mots communs aux deux côtés d'UniTrack Connect. Le serveur décide ;
// ici, on ne fait que lire et présenter ce qu'il a écrit.

const modalites = ['presentiel', 'distance', 'hybride'];
const languesCours = ['fr', 'ar', 'en'];
const niveauxCours = ['L1', 'L2', 'L3', 'M1', 'M2', 'D', 'BTS', 'autre'];
const typesOffre = ['remplacement', 'reguliere', 'ponctuelle', 'distance'];
const fuseauxReseau = [
  'Africa/Nouakchott', 'Africa/Algiers', 'Africa/Tunis', //
  'Africa/Casablanca', 'Africa/Cairo', 'Africa/Dakar', 'Africa/Bamako',
  'Africa/Abidjan', 'Africa/Niamey', 'Europe/Paris', 'Europe/London',
  'Asia/Riyadh', 'Asia/Dubai', 'America/Montreal', 'UTC',
];

/// Une clé par saisie : la renvoyer après une coupure ne crée rien de plus.
String nouvelleCle([Random? hasard]) {
  final h = hasard ?? Random.secure();
  return [for (var i = 0; i < 24; i++) h.nextInt(36).toRadixString(36)].join();
}

// ── Mots ─────────────────────────────────────────────────────────────────────

String libelleModalite(String v) => switch (v) {
      'distance' => t('À distance'),
      'hybride' => t('Hybride'),
      _ => t('Sur place'),
    };

String libelleLangue(String v) => switch (v) {
      'ar' => t('Arabe'),
      'en' => t('Anglais'),
      _ => t('Français'),
    };

String libelleNiveau(String v) => switch (v) {
      'D' => t('Doctorat'),
      'autre' => t('Autre niveau'),
      _ => v,
    };

String libelleTypeOffre(String v) => switch (v) {
      'remplacement' => t('Remplacement urgent'),
      'ponctuelle' => t('Cours ponctuel'),
      'distance' => t('Intervention à distance'),
      _ => t('Vacation régulière'),
    };

String libelleStatutDispo(String v) => switch (v) {
      'publiee' => t('Publiée'),
      'pause' => t('En pause'),
      'expiree' => t('Expirée'),
      'retiree' => t('Retirée'),
      _ => t('Brouillon'),
    };

String libelleStatutOffre(String v) => switch (v) {
      'publiee' => t('Publiée'),
      'pourvue' => t('Pourvue'),
      'expiree' => t('Expirée'),
      'annulee' => t('Annulée'),
      _ => t('Brouillon'),
    };

String libelleEtatCandidature(String v) => switch (v) {
      'envoyee' => t('Envoyée'),
      'entretien' => t('Entretien'),
      'proposition' => t('Proposition'),
      'confirmee' => t('Confirmée'),
      'refusee' => t('Non retenue'),
      'retiree' => t('Retirée'),
      _ => t('En discussion'),
    };

String libelleRemuneration(String unite) => switch (unite) {
      'seance' => t('par séance'),
      'forfait' => t('au total'),
      _ => t('par heure'),
    };

/// Ce qui reste à voir entre les deux personnes. Rien ici n'écarte quelqu'un.
String libelleAConfirmer(String v) => switch (v) {
      'horaires' => t('les horaires'),
      'niveau' => t('le niveau'),
      'ville' => t('la ville'),
      'modalite' => t('sur place ou à distance'),
      _ => t('la langue du cours'),
    };

String libelleMotifSignalement(String v) => switch (v) {
      'harcelement' => t('Messages déplacés ou harcèlement'),
      'faux-profil' => t('Personne ou établissement douteux'),
      'demande-argent' => t('Demande d\'argent'),
      _ => t('Autre problème'),
    };

/// Message écrit par le système dans une discussion.
String texteEvenement(String v, {String nom = ''}) => switch (v) {
      'contact-ouvert' => t('Demande de contact acceptée'),
      'contact-refuse' => t('Demande de contact déclinée'),
      'etat-discussion' => t('Candidature remise en discussion'),
      'etat-refusee' => t('Candidature non retenue'),
      'etat-retiree' => t('Candidature retirée'),
      'affectation' =>
        t('Une autre personne de l\'établissement suit l\'échange'),
      'entretien-accepte' => t('Entretien confirmé'),
      'entretien-annule' => t('Entretien annulé'),
      'proposition-refusee' => t('Proposition déclinée'),
      'proposition-confirmee' => t('Mission confirmée par les deux personnes'),
      'engagement-annule' => t('Mission annulée'),
      _ => t('Échange mis à jour'),
    };

// ── Horaires ─────────────────────────────────────────────────────────────────

String _date(String cle) =>
    DateTime.tryParse(cle) == null ? cle : jourMois(DateTime.parse(cle));

/// « Mardi, 14:00 – 18:00 » ou « Lun 5 janv., 14:00 – 18:00 ».
String textePlage(Map<String, dynamic> p) {
  final date = DateTime.tryParse('${p['date'] ?? ''}');
  final jour = date == null
      ? nomJour((p['jour'] as num?)?.toInt() ?? 0)
      : '${nomJourCourt(date.weekday - 1)} ${jourMois(date)}';
  return '$jour, ${valeurLtr('${p['debut']} – ${p['fin']}')}';
}

/// Plage restante : sa propre période n'est dite que si elle est plus courte
/// que celle de l'annonce.
String texteSegment(Map<String, dynamic> s, Fiche annonce) {
  final base = textePlage(s);
  final du = '${s['du'] ?? ''}', au = '${s['au'] ?? ''}';
  if ('${s['date'] ?? ''}'.isNotEmpty ||
      (du == annonce.texte('du') && au == annonce.texte('au'))) {
    return base;
  }
  return '$base (${t('du {du} au {au}', {'du': _date(du), 'au': _date(au)})})';
}

/// Moment commun trouvé par le serveur, sur plusieurs semaines ou une fois.
String texteMotif(Fiche m) => m.entier('fois') <= 1
    ? textePlage({...m.donnees, 'date': m.texte('premier')})
    : '${textePlage(m.donnees)} · ${tn(m.entier('fois'), '{n} fois', '{n} fois')}';

String textePeriode(String du, String au) => du == au
    ? _date(du)
    : t('du {du} au {au}', {'du': _date(du), 'au': _dateAnnee(au)});
String _dateAnnee(String cle) =>
    DateTime.tryParse(cle) == null ? cle : dateCourte(DateTime.parse(cle));

String ville(String fuseau) => fuseau.split('/').last.replaceAll('_', ' ');

/// L'heure affichée est toujours celle d'un lieu, et on dit lequel.
String heureDe(String fuseau) =>
    t('Heure de {ville}', {'ville': ville(fuseau)});

tz.Location lieuDe(String fuseau) {
  try {
    return tz.getLocation(fuseau.isEmpty ? 'Africa/Nouakchott' : fuseau);
  } catch (_) {
    return tz.UTC;
  }
}

/// Une séance d'une mission : [cle] est son jour, à l'heure de l'établissement.
typedef SeanceMission = ({String cle, tz.TZDateTime debut, tz.TZDateTime fin});

/// Séances d'une période, dans l'ordre. Même calcul que le serveur
/// (`functions/src/recrutement/creneaux.ts`).
List<SeanceMission> seancesDe(Fiche m) {
  final lieu = lieuDe(m.texte('fuseau'));
  final exceptions = m.textes('exceptions').toSet();
  final du = DateTime.tryParse(m.texte('du'));
  final au = DateTime.tryParse(m.texte('au'));
  if (du == null || au == null) return const [];
  tz.TZDateTime a(DateTime j, String h) {
    final [hh, mm] = h.split(':').map(int.parse).toList();
    return tz.TZDateTime(lieu, j.year, j.month, j.day, hh, mm);
  }

  final liste = <SeanceMission>[];
  for (var j = du; !j.isAfter(au); j = DateTime(j.year, j.month, j.day + 1)) {
    final cle = CalendrierUniversitaire.cleJour(j);
    if (exceptions.contains(cle)) continue;
    for (final p in m.fiches('plages')) {
      final date = p.texte('date');
      if (date.isEmpty ? p.entier('jour') == j.weekday - 1 : date == cle) {
        liste.add((
          cle: cle,
          debut: a(j, p.texte('debut')),
          fin: a(j, p.texte('fin')),
        ));
      }
    }
  }
  return liste..sort((x, y) => x.debut.compareTo(y.debut));
}

// ── Avis ─────────────────────────────────────────────────────────────────────

/// Titre et détail d'un avis reçu. Le détail reste dans l'application : il ne
/// part jamais vers l'écran verrouillé.
(String, String) texteAvis(Fiche a) {
  final d = a.sous('detail');
  final titre = d.texte('titre'), chez = d.texte('etablissement');
  final sujet = [titre, chez].where((x) => x.isNotEmpty).join(' · ');
  return switch (a.texte('type')) {
    'offre' => (
        d.entier('modifiee') == 1
            ? t('Offre modifiée')
            : d.entier('urgent') == 1
                ? t('Remplacement urgent')
                : t('Nouvelle offre de vacation'),
        sujet
      ),
    'offre-retiree' => (t('Offre clôturée'), sujet),
    'disponibilite' => (t('Enseignant disponible'), d.texte('nom')),
    'contact' => (t('Un établissement vous contacte'), sujet),
    'contact-accepte' => (t('Contact accepté'), sujet),
    'contact-refuse' => (t('Contact décliné'), sujet),
    'message' => (t('Nouveau message de recrutement'), sujet),
    'candidature' => (t('Nouvelle candidature'), sujet),
    'etat' => (t('Candidature mise à jour'), sujet),
    'entretien' => (t('Entretien'), sujet),
    'entretien-rappel' => (
        t('Rappel : entretien à venir'),
        [
          titre,
          if (d.date('debut') case final x?) seanceDatee(x),
        ].join(' · ')
      ),
    'proposition' => (
        d.entier('refus') == 1
            ? t('Proposition déclinée')
            : t('Proposition d\'horaires'),
        sujet
      ),
    'confirmation' => (t('Mission confirmée'), sujet),
    'annulation' => (t('Mission annulée'), sujet),
    'a-affecter' => (
        d.entier('affecte') == 1
            ? t('Un échange vous est confié')
            : t('Échange sans recruteur'),
        sujet
      ),
    'vacataire' => (
        d.entier('invite') == 1
            ? t('Invitation comme enseignant vacataire')
            : t('Vacataire à valider'),
        d.entier('invite') == 1 ? chez : d.texte('nom')
      ),
    'affiliation' => (
        t('Vos annonces sont en pause'),
        t('Vous n\'êtes plus rattaché à un établissement.')
      ),
    'resume' => (
        t('Offres du jour'),
        tn(d.entier('offres'), '{n} nouvelle offre', '{n} nouvelles offres')
      ),
    'expiration' => (
        d.entier('expiree') == 1
            ? t('Votre disponibilité a expiré')
            : t('Votre disponibilité expire bientôt'),
        t('Renouvelez-la si vous êtes toujours libre.')
      ),
    'aide' => (t('Réponse de l\'assistance'), d.texte('reponse')),
    _ => (t('Recrutement'), sujet),
  };
}

/// Dernière minute d'un jour, à l'heure de [lieu].
tz.TZDateTime finDuJour(DateTime jour, tz.Location lieu) =>
    tz.TZDateTime(lieu, jour.year, jour.month, jour.day, 23, 59);
