import { Transaction } from 'firebase-admin/firestore';
import { Constat, Occupation, analyser, net } from './conflits';
import { Calendrier, Creneau, MINUTE, chevauche, jourLocal, seancesEntre } from '../noyau/horaires';
import {
  Action, Ctx, Donnees, booleen, choix, dans, date, db, entier, etab, id, journalLocal, refus, texte, transaction, ts,
  versDate,
} from '../noyau';
import { intervallesDe } from '../noyau/plages';

// Calendrier des examens et des rattrapages. Aucune règle de jury : une session
// de rattrapage est ouverte par l'établissement, jamais déduite d'une note.

function lire(ctx: Ctx, d: Donnees) {
  const col = dans(ctx.institutionId, 'examens');
  const debut = date(d, 'debut'), minutes = entier(d, 'minutes', 15, 600);
  return {
    ref: d.id ? col.doc(id(d, 'id')) : col.doc(), debut, fin: new Date(debut.getTime() + minutes * MINUTE), matiereId: id(d, 'matiereId'),
    salle: texte(d, 'salle', { max: 120, facultatif: true }), groupe: texte(d, 'groupe', { max: 40, facultatif: true }),
    surveillantId: d.surveillantId ? id(d, 'surveillantId') : '',
  };
}

/**
 * Compare un examen aux autres examens et aux cours réellement tenus : un cours
 * suspendu ou férié ne gêne pas. Tout est lu dans la transaction, pour qu'un
 * planning publié au même moment soit pris en compte.
 */
async function controler(tx: Transaction, ctx: Ctx, e: ReturnType<typeof lire>) {
  const ici = (c: string) => dans(ctx.institutionId, c);
  const cal = (ctx.institution.calendrier ?? {}) as Calendrier;
  const fuseau = cal.fuseau ?? 'Africa/Nouakchott', trajet = cal.trajetMinutes ?? 0;
  const [matiere, surveillant, voisins, edts, salles, indispo] = await Promise.all([
    tx.get(ici('matieres').doc(e.matiereId)),
    e.surveillantId ? tx.get(ici('members').doc(e.surveillantId)) : null,
    // Un examen dure au plus dix heures : au-delà, rien ne peut se chevaucher.
    tx.get(ici('examens').where('debut', '>', ts(new Date(e.debut.getTime() - (600 + trajet) * MINUTE))).where('debut', '<', ts(new Date(e.fin.getTime() + trajet * MINUTE)))),
    tx.get(ici('edt').where('estActuelle', '==', true)),
    tx.get(ici('structures').where('type', '==', 'salle')),
    e.surveillantId ? tx.get(ici('indisponibilites').doc(e.surveillantId)) : null,
  ]);
  if (!matiere.exists) throw refus('matiere', 'Cette matière n\'existe pas dans l\'établissement.', 'invalid-argument');
  if (surveillant && surveillant.get('statut') !== 'actif') throw refus('surveillant', 'Ce surveillant n\'a pas d\'accès actif.', 'invalid-argument');
  const promoId = matiere.get('promoId') as string;
  const fenetre = { debut: e.debut.getTime() - trajet * MINUTE, fin: e.fin.getTime() + trajet * MINUTE };
  const cours = edts.docs.flatMap((x) => seancesEntre((x.get('creneaux') ?? []) as Creneau[], cal, fuseau, fenetre).map((s) => ({ ...s, promoId: x.id })));
  const ids = [...new Set(cours.map((x) => x.seance.matiereId).filter((x): x is string => !!x))];
  const profs = new Map((ids.length ? await tx.getAll(...ids.map((x) => ici('matieres').doc(x))) : []).map((m) => [m.id, (m.get('enseignantId') ?? '') as string]));
  const autres: Occupation[] = [
    ...voisins.docs.filter((x) => x.id !== e.ref.id && x.get('annule') !== true).map((x): Occupation => ({
      nature: 'examen', libelle: x.get('matiere') ?? '', debut: versDate(x.get('debut'))!.getTime(), fin: versDate(x.get('fin'))!.getTime(),
      salle: x.get('salle') ?? '', promoId: x.get('promoId'), groupe: x.get('groupe') ?? '', personnes: [x.get('surveillantId')].filter(Boolean),
    })),
    ...cours.map((x): Occupation => ({
      nature: 'cours', libelle: x.seance.matiere ?? '', debut: x.debut, fin: x.fin, salle: x.seance.salle ?? '', promoId: x.promoId,
      groupe: x.seance.groupe ?? '', personnes: [profs.get(x.seance.matiereId ?? '') ?? ''].filter(Boolean),
    })),
  ];
  const salle = salles.docs.find((s) => net(s.get('nom')) === net(e.salle));
  const places = e.salle ? (salle?.get('places') ?? 0) as number : 0;
  let effectif = 0;
  if (places) {
    const q = ici('inscriptions').where('promoId', '==', promoId).where('statut', '==', 'active');
    effectif = (await (e.groupe ? q.where('groupe', '==', e.groupe) : q).count().get()).data().count;
  }
  const jour = jourLocal(e.debut.getTime(), fuseau);
  const constats = analyser({
    nature: 'examen', libelle: '', debut: e.debut.getTime(), fin: e.fin.getTime(), salle: e.salle, promoId, groupe: e.groupe,
    personnes: e.surveillantId ? [e.surveillantId] : [],
  }, autres, {
    campus: (nom) => (salles.docs.find((s) => net(s.get('nom')) === net(nom))?.get('parentId') ?? '') as string,
    trajetMinutes: trajet,
    indisponibilites: intervallesDe(indispo?.get('plages') ?? [], fuseau, fenetre).filter((i) => chevauche(i, fenetre)),
    jourFerie: (cal.feries ?? []).find((f) => f.date === jour.cle)?.nom ?? null,
    jourOuvre: (cal.joursOuvres ?? [0, 1, 2, 3, 4]).includes(jour.jour), places, effectif,
  });
  return { matiere, surveillant, promoId, ...constats };
}

/** Ce que l'agent doit savoir avant d'enregistrer. N'écrit rien. */
const verifier: Action = {
  acces: { etablissement: 'structure.gerer' },
  lecture: true,
  async faire(ctx, d): Promise<{ conflits: Constat[]; avertissements: Constat[] }> {
    const e = lire(ctx, d);
    const { conflits, avertissements } = await transaction((tx) => controler(tx, ctx, e));
    return { conflits, avertissements };
  },
};

const enregistrer: Action = {
  acces: { etablissement: 'structure.gerer' },
  async faire(ctx: Ctx, d) {
    const e = lire(ctx, d);
    const visible = booleen(d, 'visible');
    const avertissements = await transaction(async (tx) => {
      // Deux agents qui planifient en même temps passent l'un après l'autre.
      const verrou = dans(ctx.institutionId, 'compteurs').doc('examens');
      await tx.get(verrou);
      const actuel = await tx.get(e.ref);
      if (actuel.get('annule') === true) throw refus('examen-annule', 'Cet examen est annulé. Créez-en un autre.');
      const c = await controler(tx, ctx, e);
      if (c.conflits.length && d.confirmer !== true) {
        throw refus('examen-conflit', 'Conflit avec un cours ou un autre examen : salle, promotion ou surveillant déjà pris. Confirmez pour enregistrer quand même.');
      }
      tx.set(verrou, { le: ts(ctx.maintenant) });
      tx.set(e.ref, {
        matiereId: e.matiereId, matiere: c.matiere.get('nom'), promoId: c.promoId, groupe: e.groupe, session: choix(d, 'session', ['normale', 'rattrapage'] as const),
        debut: ts(e.debut), fin: ts(e.fin), salle: e.salle, surveillantId: e.surveillantId,
        surveillant: c.surveillant ? `${c.surveillant.get('prenom')} ${c.surveillant.get('nom')}`.trim() : '',
        visible: visible || actuel.get('visible') === true, annule: false, majLe: ts(ctx.maintenant), majPar: ctx.uid,
      });
      journalLocal(tx, ctx, actuel.exists ? 'examen.modification' : 'examen.creation', e.ref.id, { conflits: [...new Set(c.conflits.map((x) => x.type))] });
      return c.avertissements;
    });
    return { id: e.ref.id, avertissements };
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

export const actions: Record<string, Action> = { 'examen.enregistrer': enregistrer, 'examen.verifier': verifier, 'examen.annuler': annuler, 'parametres.logo': logo };
