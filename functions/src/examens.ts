import { DocumentSnapshot } from 'firebase-admin/firestore';
import {
  Action, Ctx, booleen, choix, dans, date, db, entier, etab, id, journalLocal, refus, texte, transaction, ts,
  versDate,
} from './noyau';

// Calendrier des examens et des rattrapages. Aucune règle de jury : une session
// de rattrapage est ouverte par l'établissement, jamais déduite d'une note.

const net = (s: unknown) => String(s ?? '').trim().toLowerCase().replace(/\s+/g, ' ');

/** Même salle, même promotion ou même surveillant au même moment. */
function conflits(liste: DocumentSnapshot[], e: { id: string; debut: Date; fin: Date; salle: string; promoId: string; surveillantId: string }) {
  const trouves = new Set<string>();
  for (const x of liste) {
    if (x.id === e.id || x.get('annule') === true) continue;
    if (versDate(x.get('debut'))! >= e.fin || versDate(x.get('fin'))! <= e.debut) continue;
    if (e.salle && net(x.get('salle')) === net(e.salle)) trouves.add('salle');
    if (x.get('promoId') === e.promoId) trouves.add('promotion');
    if (e.surveillantId && x.get('surveillantId') === e.surveillantId) trouves.add('surveillant');
  }
  return [...trouves];
}

const enregistrer: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx: Ctx, d) {
    const col = dans(ctx.institutionId, 'examens');
    const ref = d.id ? col.doc(id(d, 'id')) : col.doc();
    const debut = date(d, 'debut'), minutes = entier(d, 'minutes', 15, 600);
    const fin = new Date(debut.getTime() + minutes * 60_000);
    const matiereId = id(d, 'matiereId');
    const salle = texte(d, 'salle', { max: 120, facultatif: true });
    const surveillantId = d.surveillantId ? id(d, 'surveillantId') : '';
    const visible = booleen(d, 'visible');
    await transaction(async (tx) => {
      // Deux agents qui planifient en même temps passent l'un après l'autre.
      const verrou = dans(ctx.institutionId, 'compteurs').doc('examens');
      await tx.get(verrou);
      const [actuel, matiere, surveillant, voisins] = await Promise.all([
        tx.get(ref), tx.get(dans(ctx.institutionId, 'matieres').doc(matiereId)),
        surveillantId ? tx.get(dans(ctx.institutionId, 'members').doc(surveillantId)) : null,
        // Un examen dure au plus dix heures : au-delà, rien ne peut se chevaucher.
        tx.get(col.where('debut', '>', ts(new Date(debut.getTime() - 600 * 60_000))).where('debut', '<', ts(fin))),
      ]);
      if (!matiere.exists) throw refus('matiere', 'Cette matière n\'existe pas dans l\'établissement.', 'invalid-argument');
      if (surveillant && surveillant.get('statut') !== 'actif') throw refus('surveillant', 'Ce surveillant n\'a pas d\'accès actif.', 'invalid-argument');
      if (actuel.get('annule') === true) throw refus('examen-annule', 'Cet examen est annulé. Créez-en un autre.');
      const promoId = matiere.get('promoId') as string;
      const c = conflits(voisins.docs, { id: ref.id, debut, fin, salle, promoId, surveillantId });
      if (c.length && d.confirmer !== true) {
        throw refus('examen-conflit', 'Conflit avec un autre examen : salle, promotion ou surveillant déjà pris. Confirmez pour enregistrer quand même.');
      }
      tx.set(verrou, { le: ts(ctx.maintenant) });
      tx.set(ref, {
        matiereId, matiere: matiere.get('nom'), promoId, session: choix(d, 'session', ['normale', 'rattrapage'] as const),
        debut: ts(debut), fin: ts(fin), salle, surveillantId,
        surveillant: surveillant ? `${surveillant.get('prenom')} ${surveillant.get('nom')}`.trim() : '',
        visible: visible || actuel.get('visible') === true, annule: false, majLe: ts(ctx.maintenant), majPar: ctx.uid,
      });
      journalLocal(tx, ctx, actuel.exists ? 'examen.modification' : 'examen.creation', ref.id, { conflits: c });
    });
    return { id: ref.id };
  },
};

/** Un examen déjà annoncé reste affiché « annulé », pour que personne ne vienne. */
const annuler: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx, d) {
    const ref = dans(ctx.institutionId, 'examens').doc(id(d, 'id'));
    await transaction(async (tx) => {
      const e = await tx.get(ref);
      if (!e.exists) throw refus('introuvable', 'Examen introuvable.', 'not-found');
      if (e.get('visible') === true) tx.update(ref, { annule: true, majLe: ts(ctx.maintenant), majPar: ctx.uid });
      else tx.delete(ref);
      journalLocal(tx, ctx, 'examen.annulation', ref.id);
    });
  },
};

/** Logo réduit par l'application avant l'envoi. Il sert aux écrans et aux PDF. */
const logo: Action = {
  acces: { etablissement: 'parametres.gerer' },
  async faire(ctx, d) {
    const ref = etab(ctx.institutionId).collection('identite').doc('logo');
    const png = texte(d, 'png', { max: 280_000, facultatif: true });
    const octets = Buffer.from(png, 'base64');
    if (png && !octets.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) {
      throw refus('logo', 'Le logo doit être une image PNG.', 'invalid-argument');
    }
    const lot = db.batch();
    if (png) lot.set(ref, { png, majLe: ts(ctx.maintenant) });
    else lot.delete(ref);
    journalLocal(lot, ctx, 'parametres', 'logo', { retire: !png });
    await lot.commit();
  },
};

export const actions: Record<string, Action> = { 'examen.enregistrer': enregistrer, 'examen.annuler': annuler, 'parametres.logo': logo };
