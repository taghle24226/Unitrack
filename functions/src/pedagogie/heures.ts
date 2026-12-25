import { DocumentData, FieldValue } from 'firebase-admin/firestore';
import { Calendrier, Creneau, MINUTE, aLieu, instant } from '../noyau/horaires';
import {
  Action, choix, dans, entier, id, interdit, journalLocal, membreActif, refus, texte, transaction, ts,
} from '../noyau';
import { cleJour, plages } from '../noyau/plages';

// Heures d'enseignement. Une heure planifiée n'est ni assurée ni due : chaque
// nature est tenue séparément, et ce qui n'est pas renseigné reste inconnu.
// Aucun barème de rémunération n'est calculé.

/** L'enseignant dit quand il n'est pas là, jamais pourquoi. */
const indisponibilites: Action = {
  acces: { etablissement: 'classes.enseigner' },
  async faire(ctx, d) {
    await dans(ctx.institutionId, 'indisponibilites').doc(ctx.uid).set({ plages: plages(d, 'plages', 60), majLe: ts(ctx.maintenant) });
  },
};

/** Une séance du planning a eu lieu, ou non. Déclarée par qui l'enseigne. */
const declarer: Action = {
  acces: { etablissement: 'classes.enseigner' },
  async faire(ctx, d) {
    const promoId = id(d, 'promoId'), seanceId = texte(d, 'seanceId', { max: 120 }), jour = cleJour(d, 'date');
    const statut = choix(d, 'statut', ['assuree', 'annulee'] as const);
    const motif = texte(d, 'motif', { max: 200, facultatif: true });
    const cal = (ctx.institution.calendrier ?? {}) as Calendrier, fuseau = cal.fuseau ?? 'Africa/Nouakchott';
    const ref = dans(ctx.institutionId, 'heures').doc(`${jour}_${promoId}_${seanceId.replace(/[^\w-]/g, '')}`);
    await transaction(async (tx) => {
      const [edt, avant] = await Promise.all([tx.get(dans(ctx.institutionId, 'edt').doc(promoId)), tx.get(ref)]);
      const s = ((edt.get('creneaux') ?? []) as Creneau[]).find((x) => idSeance(x) === seanceId);
      if (!s || !s.matiereId || !aLieu(s, cal, jour)) throw refus('seance', 'Cette séance n\'est pas au planning ce jour-là.');
      const matiere = await tx.get(dans(ctx.institutionId, 'matieres').doc(s.matiereId));
      if (matiere.get('enseignantId') !== ctx.uid) throw interdit();
      const debut = instant(jour, s.heure, fuseau), fin = instant(jour, s.fin, fuseau);
      if (statut === 'assuree' && debut > ctx.maintenant.getTime()) throw refus('seance-avenir', 'Cette séance n\'a pas encore commencé.');
      if (avant.get('valide') === true) throw refus('heures-validees', 'Ces heures sont déjà validées par la scolarité.');
      tx.set(ref, {
        uid: ctx.uid, nom: `${ctx.membre.prenom} ${ctx.membre.nom}`.trim(), nature: 'cours', promoId, seanceId, matiereId: s.matiereId, matiere: s.matiere ?? '',
        date: jour, debut: ts(new Date(debut)), fin: ts(new Date(fin)), minutes: Math.round((fin - debut) / MINUTE), statut, motif, valide: false,
        declareLe: ts(ctx.maintenant), corrections: avant.get('corrections') ?? [],
      });
    });
    return { id: ref.id };
  },
};

/** Même identifiant que l'application pour une séance d'avant les identifiants. */
export const idSeance = (s: Creneau) => s.id ?? `${s.jour ?? 0}-${String(s.heure ?? '').replaceAll(':', '')}-${s.matiereId ?? ''}`;

/** La scolarité valide ou corrige ; chaque correction garde l'ancienne valeur. */
const valider: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx, d) {
    const ref = dans(ctx.institutionId, 'heures').doc(id(d, 'id'));
    const motif = texte(d, 'motif', { max: 300, facultatif: true });
    await transaction(async (tx) => {
      const h = await tx.get(ref);
      if (!h.exists) throw refus('introuvable', 'Déclaration introuvable.', 'not-found');
      const minutes = d.minutes === undefined ? h.get('minutes') as number : entier(d, 'minutes', 0, 1440);
      const statut = choix(d, 'statut', ['assuree', 'annulee'] as const, h.get('statut'));
      const change = minutes !== h.get('minutes') || statut !== h.get('statut');
      if (change && !motif) throw refus('motif', 'Indiquez le motif de la correction.', 'invalid-argument');
      if (!change && h.get('valide') === true) return;
      tx.update(ref, {
        minutes, statut, valide: true, valideePar: ctx.uid, valideeLe: ts(ctx.maintenant),
        ...(change ? {
          corrections: FieldValue.arrayUnion({ par: `${ctx.membre.prenom} ${ctx.membre.nom}`.trim(), le: ts(ctx.maintenant), minutes: h.get('minutes'), statut: h.get('statut'), motif }),
        } : {}),
      });
      journalLocal(tx, ctx, change ? 'heures.correction' : 'heures.validation', ref.id);
    });
  },
};

/** Obligation telle que l'établissement la connaît. Rien n'est supposé. */
const contrat: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx, d) {
    const uid = id(d, 'uid');
    const ref = dans(ctx.institutionId, 'charges').doc(uid);
    const statut = choix(d, 'statut', ['permanent', 'vacataire', 'inconnu'] as const);
    const heures = d.heures === undefined || d.heures === null || d.heures === '' ? null : entier(d, 'heures', 1, 3000);
    await transaction(async (tx) => {
      const m = (await tx.get(dans(ctx.institutionId, 'members').doc(uid))).data() as DocumentData | undefined;
      if (!membreActif(m, ctx.maintenant) || !(m.roles ?? []).includes('enseignant')) throw refus('enseignant', 'Cette personne n\'enseigne pas ici.', 'invalid-argument');
      tx.set(ref, { statut, heures, periode: choix(d, 'periode', ['semaine', 'semestre', 'annee'] as const, 'annee'), majLe: ts(ctx.maintenant), majPar: ctx.uid });
      journalLocal(tx, ctx, 'charge.contrat', uid, { statut, heures });
    });
  },
};

export const actions: Record<string, Action> = {
  'indisponibilites.enregistrer': indisponibilites, 'heures.declarer': declarer, 'heures.valider': valider, 'charge.contrat': contrat,
};
