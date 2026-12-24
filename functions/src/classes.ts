import { DocumentData, DocumentSnapshot, FieldValue, Transaction } from 'firebase-admin/firestore';
import { ciblesDe } from './inscriptions';
import {
  Action, Ctx, booleen, choix, code, dans, db, entier, etab, id, interdit, journalLocal, limiter, membreActif, plusJours, refus, texte, textes, ts, versDate,
} from './noyau';
import { anneeUniversitaire } from './inscriptions';

const col = (ctx: Ctx) => dans(ctx.institutionId, 'classes');

/** Un code d'invitation ne donne jamais ce droit : il vient du rôle. */
const peutGerer = (ctx: Ctx, c: DocumentData) =>
  ctx.droits.has('classes.gerer') || (ctx.droits.has('classes.enseigner') && c.enseignants.includes(ctx.uid));

async function classe(tx: Transaction, ctx: Ctx, classeId: string, gestion = true): Promise<DocumentSnapshot> {
  const c = await tx.get(col(ctx).doc(classeId));
  if (!c.exists) throw refus('introuvable', 'Classe introuvable.', 'not-found');
  if (gestion && !peutGerer(ctx, c.data()!)) throw interdit();
  return c;
}

const ouverte = (c: DocumentSnapshot) => {
  if (c.get('archivee')) throw refus('classe-archivee', 'Cette classe est archivée.');
};

async function enseignants(ctx: Ctx, uids: string[]) {
  const s = uids.length ? await db.getAll(...uids.map((u) => dans(ctx.institutionId, 'members').doc(u))) : [];
  if (s.some((m) => !membreActif(m.data(), ctx.maintenant) || !m.get('roles').includes('enseignant'))) {
    throw refus('enseignant', 'Cette personne n\'enseigne pas dans l\'établissement.', 'invalid-argument');
  }
  return s;
}

/** Les classes d'un membre et ce qu'elles lui donnent à lire vont ensemble. */
const attacher = (m: DocumentSnapshot, classeId: string, dedans = true) => {
  const classes = ((m.get('classes') ?? []) as string[]).filter((x) => x !== classeId).concat(dedans ? [classeId] : []);
  return { classes, cibles: ciblesDe(m.get('promoId') ?? '', classes) };
};

const creer: Action = {
  acces: { etablissement: ['classes.gerer', 'classes.enseigner'] },
  async faire(ctx, d) {
    const gere = ctx.droits.has('classes.gerer');
    // L'enseignant ouvre une classe pour une matière qui lui est attribuée.
    const matiere = await dans(ctx.institutionId, 'matieres').doc(id(d, 'matiereId')).get();
    if (!matiere.exists || (!gere && matiere.get('enseignantId') !== ctx.uid)) throw interdit();
    const uids = gere ? [...new Set([...textes(d, 'enseignants', 10), ...(matiere.get('enseignantId') ? [matiere.get('enseignantId') as string] : [])])] : [ctx.uid];
    const profs = await enseignants(ctx, uids);
    const ref = col(ctx).doc();
    const lot = db.batch();
    lot.create(ref, {
      nom: texte(d, 'nom', { max: 120 }), matiereId: matiere.id, matiere: matiere.get('nom'), promoId: matiere.get('promoId'),
      anneeUniv: anneeUniversitaire(ctx), enseignants: uids, enseignantsNoms: profs.map((m) => `${m.get('prenom')} ${m.get('nom')}`.trim()),
      ouverte: true, approbation: booleen(d, 'approbation'), reservePromo: booleen(d, 'reservePromo', true), archivee: false,
      groupes: textes(d, 'groupes', 20), participants: 0, creeLe: ts(ctx.maintenant),
    });
    for (const m of profs) lot.update(m.ref, attacher(m, ref.id));
    journalLocal(lot, ctx, 'classe.creation', ref.id);
    await lot.commit();
    return { classeId: ref.id };
  },
};

const modifier: Action = {
  acces: { etablissement: ['classes.gerer', 'classes.enseigner'] },
  async faire(ctx, d) {
    await db.runTransaction(async (tx) => {
      const c = await classe(tx, ctx, id(d, 'classeId'));
      ouverte(c);
      tx.update(c.ref, {
        nom: texte(d, 'nom', { max: 120 }), ouverte: booleen(d, 'ouverte', true), approbation: booleen(d, 'approbation'),
        reservePromo: booleen(d, 'reservePromo', true), groupes: textes(d, 'groupes', 20),
      });
    });
  },
};

/** Coenseignant ajouté ou retiré ; il reste toujours un responsable. */
const coenseignant: Action = {
  acces: { etablissement: ['classes.gerer', 'classes.enseigner'] },
  async faire(ctx, d) {
    const uid = id(d, 'uid'), ajouter = booleen(d, 'ajouter', true);
    if (ajouter) await enseignants(ctx, [uid]);
    await db.runTransaction(async (tx) => {
      const c = await classe(tx, ctx, id(d, 'classeId'));
      ouverte(c);
      const apres = ajouter ? [...new Set([...c.get('enseignants'), uid])] : (c.get('enseignants') as string[]).filter((u) => u !== uid);
      if (!apres.length) throw refus('dernier-enseignant', 'Une classe garde au moins un enseignant.');
      const noms = await tx.getAll(...apres.map((u) => dans(ctx.institutionId, 'members').doc(u)));
      const vise = await tx.get(dans(ctx.institutionId, 'members').doc(uid));
      tx.update(c.ref, { enseignants: apres, enseignantsNoms: noms.map((m) => `${m.get('prenom')} ${m.get('nom')}`.trim()) });
      if (vise.exists) tx.update(vise.ref, attacher(vise, c.id, ajouter));
      journalLocal(tx, ctx, ajouter ? 'classe.coenseignant' : 'classe.retraitEnseignant', c.id, { uid });
    });
  },
};

/** Le nouveau code remplace l'ancien : un lien ou un QR partagé s'éteint. */
const gererCode: Action = {
  acces: { etablissement: ['classes.gerer', 'classes.enseigner'] },
  async faire(ctx, d) {
    const nouveau = choix(d, 'operation', ['renouveler', 'revoquer'] as const) === 'renouveler' ? code(7) : null;
    const jours = entier(d, 'jours', 1, 180, 14);
    return db.runTransaction(async (tx) => {
      const c = await classe(tx, ctx, id(d, 'classeId'));
      ouverte(c);
      const inv = c.ref.collection('prive').doc('invitation');
      const ancien = (await tx.get(inv)).get('code') as string | undefined;
      const index = dans(ctx.institutionId, 'codes_classes');
      if (ancien) tx.delete(index.doc(ancien));
      const expireLe = plusJours(ctx.maintenant, jours);
      if (nouveau) tx.create(index.doc(nouveau), { classeId: c.id, expireLe: ts(expireLe) });
      tx.set(inv, nouveau ? { code: nouveau, expireLe: ts(expireLe) } : {});
      return nouveau ? { code: nouveau, expireLe: expireLe.toISOString() } : {};
    });
  },
};

function admettre(tx: Transaction, ctx: Ctx, c: DocumentSnapshot, m: DocumentSnapshot, groupe: string) {
  tx.set(c.ref.collection('participants').doc(m.id), {
    uid: m.id, nom: `${m.get('prenom')} ${m.get('nom')}`.trim(), matricule: m.get('matricule') ?? '', groupe, statut: 'actif', depuis: ts(ctx.maintenant),
  });
  tx.update(m.ref, attacher(m, c.id));
  tx.update(c.ref, { participants: FieldValue.increment(1) });
}

const rejoindre: Action = {
  acces: { etablissement: 'classes.rejoindre' },
  async faire(ctx, d) {
    // Freine la recherche d'un code au hasard.
    await limiter(`classe:${ctx.institutionId}:${ctx.uid}`, 10, 10, ctx.maintenant);
    const saisi = texte(d, 'code', { max: 20 }).toUpperCase().replace(/[\s-]/g, '');
    if (!/^[A-Z0-9]+$/.test(saisi)) throw refus('code-classe', 'Code de classe incorrect ou expiré.', 'not-found');
    return db.runTransaction(async (tx) => {
      const i = await tx.get(dans(ctx.institutionId, 'codes_classes').doc(saisi));
      if (!i.exists || versDate(i.get('expireLe'))! <= ctx.maintenant) throw refus('code-classe', 'Code de classe incorrect ou expiré.', 'not-found');
      const c = await classe(tx, ctx, i.get('classeId'), false);
      ouverte(c);
      if (!c.get('ouverte')) throw refus('classe-fermee', 'Cette classe n\'accepte plus d\'inscription.');
      const m = await tx.get(dans(ctx.institutionId, 'members').doc(ctx.uid));
      const p = await tx.get(c.ref.collection('participants').doc(ctx.uid));
      if (p.get('statut') === 'actif' || p.get('statut') === 'demande') return { classeId: c.id, statut: p.get('statut') };
      if (p.get('statut') === 'exclu') throw refus('classe-exclu', 'Demandez à l\'enseignant de vous réintégrer.', 'permission-denied');
      if (c.get('reservePromo') && m.get('promoId') !== c.get('promoId')) throw refus('classe-promo', 'Cette classe est réservée à une autre promotion.');
      if ((m.get('classes') ?? []).length >= 28) throw refus('classes-max', 'Vous êtes déjà dans trop de classes.');
      if (c.get('approbation')) {
        tx.set(p.ref, { uid: ctx.uid, nom: `${m.get('prenom')} ${m.get('nom')}`.trim(), matricule: m.get('matricule') ?? '', groupe: '', statut: 'demande', depuis: ts(ctx.maintenant) });
        return { classeId: c.id, statut: 'demande', nom: c.get('nom') };
      }
      admettre(tx, ctx, c, m, '');
      return { classeId: c.id, statut: 'actif', nom: c.get('nom') };
    });
  },
};

const participant: Action = {
  acces: { etablissement: ['classes.gerer', 'classes.enseigner'] },
  async faire(ctx, d) {
    const operation = choix(d, 'operation', ['ajouter', 'accepter', 'refuser', 'exclure', 'groupe'] as const);
    const uid = id(d, 'uid');
    await db.runTransaction(async (tx) => {
      const c = await classe(tx, ctx, id(d, 'classeId'));
      ouverte(c);
      const p = await tx.get(c.ref.collection('participants').doc(uid));
      const m = await tx.get(dans(ctx.institutionId, 'members').doc(uid));
      const statut = p.get('statut');
      const groupe = texte(d, 'groupe', { max: 40, facultatif: true });
      if (groupe && !(c.get('groupes') as string[]).includes(groupe)) throw refus('groupe', 'Ce groupe n\'existe pas dans la classe.', 'invalid-argument');
      switch (operation) {
        case 'ajouter':
        case 'accepter':
          if (statut === 'actif') return;
          if (operation === 'accepter' && statut !== 'demande') throw refus('demande', 'Aucune demande en attente.');
          if (!membreActif(m.data(), ctx.maintenant) || !m.get('roles').includes('etudiant')) throw refus('etudiant', 'Cet étudiant n\'est pas actif dans l\'établissement.', 'invalid-argument');
          admettre(tx, ctx, c, m, groupe);
          break;
        case 'refuser':
          if (statut !== 'demande') throw refus('demande', 'Aucune demande en attente.');
          tx.delete(p.ref);
          break;
        case 'exclure': {
          if (statut !== 'actif') return;
          tx.update(p.ref, { statut: 'exclu' });
          if (m.exists) tx.update(m.ref, attacher(m, c.id, false));
          tx.update(c.ref, { participants: FieldValue.increment(-1) });
          break;
        }
        case 'groupe':
          if (statut !== 'actif') throw refus('demande', 'Cet étudiant n\'est pas dans la classe.');
          tx.update(p.ref, { groupe });
      }
      journalLocal(tx, ctx, `classe.${operation}`, c.id, { uid });
    });
  },
};

/** Fin d'année : le contenu reste lisible, plus rien ne s'y ajoute. */
const archiver: Action = {
  acces: { etablissement: ['classes.gerer', 'classes.enseigner'] },
  async faire(ctx, d) {
    const archivee = booleen(d, 'archivee', true);
    await db.runTransaction(async (tx) => {
      const c = await classe(tx, ctx, id(d, 'classeId'));
      const inv = await tx.get(c.ref.collection('prive').doc('invitation'));
      if (archivee && inv.get('code')) {
        tx.delete(dans(ctx.institutionId, 'codes_classes').doc(inv.get('code')));
        tx.set(inv.ref, {});
      }
      tx.update(c.ref, { archivee, ouverte: !archivee });
      journalLocal(tx, ctx, archivee ? 'classe.archivage' : 'classe.reprise', c.id);
    });
  },
};

/**
 * Reporte des corrections publiées dans le carnet, sur décision de
 * l'enseignant. La note écrite est la moyenne des devoirs choisis : reporter
 * deux fois remplace la valeur, sans rien additionner. C'est une note de
 * contrôle, pas un résultat officiel.
 */
const reporter: Action = {
  acces: { etablissement: 'classes.enseigner' },
  async faire(ctx, d) {
    const matiereId = id(d, 'matiereId'), champ = choix(d, 'champ', ['td', 'tp', 'examen'] as const);
    const devoirIds = textes(d, 'devoirs', 10);
    if (!devoirIds.length) throw refus('devoirs', 'Choisissez au moins un devoir.', 'invalid-argument');
    const racine = etab(ctx.institutionId);
    const [matiere, ...devoirs] = await db.getAll(racine.collection('matieres').doc(matiereId), ...devoirIds.map((x) => racine.collection('devoirs').doc(x)));
    if (matiere.get('enseignantId') !== ctx.uid || devoirs.some((x) => x.get('enseignantId') !== ctx.uid || x.get('matiereId') !== matiereId)) throw interdit();
    const annee = anneeUniversitaire(ctx);
    const rendus = await racine.collection('rendus').where('enseignantId', '==', ctx.uid).where('matiereId', '==', matiereId).get();
    const notes = new Map<string, number[]>();
    for (const r of rendus.docs) {
      if (!devoirIds.includes(r.get('devoirId')) || r.get('statut') !== 'corrige' || typeof r.get('note') !== 'number') continue;
      notes.set(r.get('etudiantId'), [...(notes.get(r.get('etudiantId')) ?? []), r.get('note')]);
    }
    // Un devoir manquant n'est ni un zéro ni ignoré : l'étudiant est signalé.
    const complets = [...notes].filter(([, l]) => l.length === devoirIds.length);
    if (complets.length > 400) throw refus('volume', 'Trop d\'étudiants pour un seul report.');
    if (booleen(d, 'simulation', true)) {
      return { reportes: complets.length, incomplets: [...notes].filter(([, l]) => l.length < devoirIds.length).map(([u]) => u) };
    }
    const lot = db.batch();
    for (const [uid, l] of complets) {
      const note = Math.round((l.reduce((a, b) => a + b, 0) / l.length) * 100) / 100;
      lot.set(racine.collection('notes').doc(`${matiereId}_${uid}_${annee}`), {
        etudiantId: uid, matiereId, anneeUniv: annee, [champ]: note, updatedAt: ts(ctx.maintenant), [`source_${champ}`]: devoirIds,
      }, { merge: true });
    }
    lot.set(racine.collection('reports').doc(`${matiereId}_${champ}_${annee}`), { matiereId, champ, annee, devoirs: devoirIds, enseignantId: ctx.uid, nombre: complets.length, le: ts(ctx.maintenant) });
    journalLocal(lot, ctx, 'carnet.report', matiereId, { champ, devoirs: devoirIds, nombre: complets.length });
    await lot.commit();
    return { reportes: complets.length, incomplets: [...notes].filter(([, l]) => l.length < devoirIds.length).map(([u]) => u) };
  },
};

export const actions: Record<string, Action> = {
  'classe.creer': creer, 'classe.modifier': modifier, 'classe.coenseignant': coenseignant, 'classe.code': gererCode, 'classe.rejoindre': rejoindre,
  'classe.participant': participant, 'classe.archiver': archiver, 'carnet.reporter': reporter,
};
