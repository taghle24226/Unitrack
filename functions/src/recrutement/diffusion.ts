import { DocumentData, FieldPath, FieldValue, Transaction, WriteBatch } from 'firebase-admin/firestore';
import { Ctx, dans, db, droitsDe, empreinte, etab, plusJours, transaction, ts, versDate } from '../noyau';
import { deposer, traiterAvec } from '../noyau/file';
import { nettoyer } from './cv';
import { aAffecter, agents } from './fils';
import { Avis, TypeAvis, affiliations, boite, equipe, passe, peutRecruter, prevenir, rs } from './modele';
import { clore, etatOffre, prevenirCandidats } from './offres';
import { annoncerDispo, estDestinataire, partenaires } from './profil';
import './envoi';

// Diffusion en différé, par pages bornées. L'état de l'annonce est relu à chaque
// page : une offre retirée cesse aussitôt d'être annoncée.

const PAGE = 200;
const DUREE_JOURS = 60;

/** Range l'avis dans chaque boîte. Déjà rangé, il n'est ni doublé ni relancé. */
async function ranger(uids: string[], avis: DocumentData & { type: TypeAvis }, idAvis: string, cleEnvoi: string, maintenant: Date, silencieux: Set<string> = new Set()) {
  if (!uids.length) return;
  const refs = uids.map((u) => boite(u).doc(idAvis));
  const deja = await db.getAll(...refs);
  const neufs = refs.filter((_, i) => !deja[i].exists || (avis.rang ?? 0) > (deja[i].get('rang') ?? 0));
  if (!neufs.length) return;
  const lot = db.batch();
  neufs.forEach((r) => lot.set(r, { ...avis, uid: r.parent.parent!.id, lu: false, caduque: false, creeLe: ts(maintenant), expireLe: ts(plusJours(maintenant, DUREE_JOURS)) }));
  const envoyer = neufs.map((r) => r.parent.parent!.id).filter((u) => !silencieux.has(u));
  // Boîte et envoi dans le même lot : l'un n'existe jamais sans l'autre.
  if (envoyer.length) deposer(lot, 'reseau.push', `${cleEnvoi}:${empreinte(envoyer.join())}`, { uids: envoyer, type: avis.type, cle: idAvis, lien: avis.lien }, maintenant);
  await lot.commit();
}

traiterAvec('reseau.avis', async (d, _s, maintenant) => {
  const a = d as Avis;
  let uids = a.uids ?? [];
  if (a.equipe) {
    const habilites = new Set((await agents(a.equipe.institutionId, a.equipe.droit, maintenant)).map((m) => m.id));
    uids = a.uids ? a.uids.filter((u) => habilites.has(u)) : [...habilites];
  }
  // Les messages d'un même fil tiennent dans un seul avis, le plus récent.
  const fil = a.type === 'message', rang = Number(a.detail?.n ?? 0);
  if (fil && uids.length) {
    const lus = await db.getAll(...uids.map((u) => boite(u, 'fils').doc(a.lien.id)));
    uids = uids.filter((_, i) => ((lus[i].get('lus') ?? 0) as number) < rang);
  }
  await ranger(uids, { type: a.type, lien: a.lien, detail: a.detail ?? {}, rang: fil ? rang : 0 }, fil ? `message-${a.lien.id}` : empreinte(a.cle).slice(0, 32), a.cle, maintenant);
});

// ── Offres ───────────────────────────────────────────────────────────────────

traiterAvec('reseau.offre', async ({ id, version }, suite, maintenant) => {
  const o = (await rs('offres').doc(id).get()).data();
  if (!o || etatOffre(o, maintenant) !== 'publiee' || o.versionAlerte !== version) return;
  let q = rs('profils').where('alertes', '==', true).where('cles', 'array-contains-any', o.disciplines).orderBy(FieldPath.documentId()).limit(PAGE);
  if (suite) q = q.startAfter(suite.apres);
  const page = await q.get();
  const net = (s: string) => s.normalize('NFD').replace(/\p{M}/gu, '').trim().toLowerCase();
  const vises = page.docs.filter((p) => {
    const x = p.data(), refuse = [...(x.exclus ?? []), ...(x.bloques ?? [])];
    // Seuls ses propres réglages écartent quelqu'un ; un horaire inconnu, non.
    return x.verifie === true && !refuse.includes(o.institutionId) && (!x.modalites?.length || x.modalites.includes(o.modalite))
      && (o.modalite === 'distance' || !x.villes?.length || !o.ville || x.villes.some((v: string) => net(v) === net(o.ville)));
  });
  await ranger(vises.map((p) => p.id), {
    type: 'offre', rang: version, lien: { ecran: 'offre', id, institutionId: '' }, detail: { titre: o.matiere, etablissement: o.etablissement, urgent: o.type === 'remplacement' ? 1 : 0, modifiee: version > 1 ? 1 : 0 },
  }, `offre-${id}`, `offre:${id}:${version}`, maintenant, new Set(vises.filter((p) => p.get('mode') === 'resume').map((p) => p.id)));
  if (page.size === PAGE) return { suite: { apres: page.docs[PAGE - 1].id } };
  return undefined;
});

/** Marque caduques les alertes d'une annonce, dans toutes les boîtes. */
async function perimer(cibleId: string, type: TypeAvis) {
  const s = await db.collectionGroup('notifications').where('lien.id', '==', cibleId).where('type', '==', type).where('caduque', '==', false).limit(400).get();
  const lot = db.batch();
  s.docs.forEach((n) => lot.update(n.ref, { caduque: true, lu: true }));
  await lot.commit();
  return s.size === 400;
}
traiterAvec('reseau.offre.fin', async ({ id }, _s, maintenant) => {
  if (await perimer(id, 'offre')) return { suite: {} };
  const o = (await rs('offres').doc(id).get()).data();
  if (o) await prevenirCandidats({ maintenant } as Ctx, id, o.statut);
  return undefined;
});

// ── Disponibilités ───────────────────────────────────────────────────────────

/** Ce qu'un établissement voit. Ni destinataires, ni exclusions, ni agenda. */
export const ficheDe = (x: DocumentData, dispoId: string, origines: string[]): DocumentData => ({
  disponibiliteId: dispoId, nom: x.nom ?? '', disciplines: x.disciplines, matieres: x.matieres, niveaux: x.niveaux, ville: x.ville, modalites: x.modalites, langues: x.langues, presentation: x.presentation,
  hebdoMax: x.hebdoMax, libres: x.libres, fuseau: x.fuseau, du: x.du, au: x.au, expireLe: x.expireLe, publieeLe: x.publieeLe, version: x.version, origines: x.masquerOrigine === false ? origines : [],
});

traiterAvec('reseau.disponibilite', async ({ id, version }, _s, maintenant) => {
  const ref = rs('disponibilites').doc(id), x = (await ref.get()).data();
  if (!x || x.version !== version) return;
  const recus = await ref.collection('destinataires').get();
  let voulus: string[] = [], origines: string[] = [];
  if (x.statut === 'publiee' && !passe(x.expireLe, maintenant)) {
    const [chez, tous, profil] = await Promise.all([affiliations(x.uid, maintenant), partenaires(), rs('profils').doc(x.uid).get()]);
    const bloquants = tous.length ? await db.getAll(...tous.map((p) => rs('equipes').doc(p.id))) : [];
    const refuse = (profil.get('bloques') ?? []) as string[];
    if (chez.length) voulus = tous.filter((p, i) => estDestinataire(p.id, x, chez) && !refuse.includes(p.id) && !((bloquants[i].get('bloques') ?? []) as string[]).includes(x.uid)).map((p) => p.id);
    if (x.masquerOrigine === false && chez.length) origines = (await db.getAll(...chez.map(etab))).map((e) => (e.get('nom') ?? '') as string);
  }
  const avant = new Set(recus.docs.map((r) => r.id)), fiche = ficheDe(x, id, origines);
  const changements: ((w: WriteBatch) => void)[] = [
    ...recus.docs.filter((r) => !voulus.includes(r.id)).map((r) => (w: WriteBatch) => { w.delete(equipe(r.id).doc(id)); w.delete(r.ref); }),
    ...voulus.map((inst) => (w: WriteBatch) => {
      w.set(equipe(inst).doc(id), fiche);
      if (avant.has(inst)) return;
      w.set(ref.collection('destinataires').doc(inst), { le: ts(maintenant) });
      // Une remise en ligne prévient de nouveau ; une simple correction, non.
      deposer(w, 'reseau.avis', `dispo:${id}:${inst}:${version}`, {
        cle: `dispo:${id}:${inst}:${version}`, type: 'disponibilite', lien: { ecran: 'disponibilite', id, institutionId: inst }, detail: { nom: x.nom ?? '' }, equipe: { institutionId: inst, droit: 'recrutement.consulter' },
      }, maintenant);
    }),
  ];
  for (let i = 0; i < changements.length; i += 120) {
    const lot = db.batch();
    changements.slice(i, i + 120).forEach((f) => f(lot));
    await lot.commit();
  }
  if (x.statut !== 'publiee') while (await perimer(id, 'disponibilite'));
});

traiterAvec('reseau.entretien', async ({ filId, entretienId }, _s, maintenant) => {
  const [f, e] = await Promise.all([rs('fils').doc(filId).get(), rs('fils').doc(filId).collection('entretiens').doc(entretienId).get()]);
  if (e.get('statut') !== 'accepte' || !['ouvert'].includes(f.get('statut'))) return;
  const lien = { ecran: 'fil' as const, id: filId }, detail = { titre: f.get('titre') ?? '', debut: versDate(e.get('choisi.debut'))!.toISOString() };
  const lot = db.batch();
  prevenir(lot, maintenant, { cle: `rappel:${entretienId}:e`, type: 'entretien-rappel', lien, uids: [f.get('enseignantId')], detail });
  prevenir(lot, maintenant, { cle: `rappel:${entretienId}:s`, type: 'entretien-rappel', lien: { ...lien, institutionId: f.get('institutionId') }, uids: f.get('recruteurs'), equipe: { institutionId: f.get('institutionId'), droit: 'recrutement.repondre' }, detail });
  await lot.commit();
});

// ── Départs ──────────────────────────────────────────────────────────────────

/** Vrai si l'écriture d'un membre peut changer ce qu'il peut faire ici. */
export const toucheReseau = (avant: DocumentData | undefined, apres: DocumentData | undefined) => {
  const signe = (m: DocumentData | undefined) => JSON.stringify(m ? [m.statut, [...(m.roles ?? [])].sort(), [...(m.droits ?? [])].sort(), versDate(m.accesDu), versDate(m.accesAu)] : null);
  const concerne = (m: DocumentData | undefined) => !!m && (((m.roles ?? []) as string[]).includes('enseignant') || droitsDe(m).has('recrutement.repondre'));
  return (concerne(avant) || concerne(apres)) && signe(avant) !== signe(apres);
};

/** Plus d'établissement : les annonces sont suspendues, rien n'est supprimé. */
async function verifierEnseignant(uid: string, maintenant: Date) {
  const ref = rs('profils').doc(uid);
  await transaction(async (tx: Transaction) => {
    const [p, chez, dispos] = await Promise.all([tx.get(ref), affiliations(uid, maintenant, tx), tx.get(rs('disponibilites').where('uid', '==', uid).where('statut', '==', 'publiee'))]);
    if (!p.exists || (p.get('verifie') === true) === chez.length > 0) return;
    if (chez.length) { tx.update(ref, { verifie: true }); return; }
    const n = ((p.get('departs') ?? 0) as number) + 1;
    tx.update(ref, { verifie: false, departs: n });
    dispos.docs.forEach((x) => {
      tx.update(x.ref, { statut: 'pause', motifPause: 'affiliation', version: x.get('version') + 1, majLe: ts(maintenant) });
      annoncerDispo(tx, x.id, x.get('version') + 1, maintenant);
    });
    prevenir(tx, maintenant, { cle: `affiliation:${uid}:${n}`, type: 'affiliation', lien: { ecran: 'opportunites', id: '' }, uids: [uid] });
  });
}

/** Un agent qui n'est plus habilité perd ses fils et ses offres. */
async function verifierRecruteur(institutionId: string, uid: string, maintenant: Date) {
  const m = (await dans(institutionId, 'members').doc(uid).get()).data();
  if (peutRecruter(m, 'recrutement.repondre', maintenant)) return;
  for (const c of ['fils', 'offres', 'candidatures']) {
    for (;;) {
      const s = await rs(c).where('institutionId', '==', institutionId).where('recruteurs', 'array-contains', uid).limit(100).get();
      if (s.empty) break;
      const lot = db.batch();
      for (const x of s.docs) {
        lot.update(x.ref, { recruteurs: FieldValue.arrayRemove(uid) });
        if (c === 'fils' && (x.get('recruteurs') as string[]).length === 1 && ['demande', 'ouvert'].includes(x.get('statut'))) aAffecter(lot as unknown as Transaction, maintenant, x.id, x.data(), `depart:${uid}:${x.get('messages')}`);
      }
      await lot.commit();
    }
  }
}
traiterAvec('reseau.membre', async ({ institutionId, uid }, _s, maintenant) => {
  await verifierEnseignant(uid, maintenant);
  await verifierRecruteur(institutionId, uid, maintenant);
});
export async function membreModifie(institutionId: string, uid: string, eventId: string, maintenant: Date) {
  const lot = db.batch();
  deposer(lot, 'reseau.membre', eventId, { institutionId, uid }, maintenant);
  await lot.commit().catch((e: { code?: unknown }) => { if (e.code !== 6) throw e; });
}

// ── Chaque jour ──────────────────────────────────────────────────────────────

const ETAPES = ['dispos', 'offres', 'rappels', 'profils', 'recruteurs', 'resumes', 'avis', 'cv'] as const;
/** Une étape par passage, reprise là où elle s'est arrêtée. */
traiterAvec('reseau.quotidien', async ({ jour }, suite, maintenant) => {
  const etape = (suite?.etape ?? ETAPES[0]) as (typeof ETAPES)[number], apres = (suite?.apres ?? '') as string;
  const suivante = () => { const i = ETAPES.indexOf(etape) + 1; return i < ETAPES.length ? { suite: { etape: ETAPES[i], apres: '' } } : undefined; };
  const encore = (dernier: string) => ({ suite: { etape, apres: dernier } });
  const m = ts(maintenant);
  if (etape === 'dispos') {
    const s = await rs('disponibilites').where('statut', '==', 'publiee').where('expireLe', '<=', m).limit(100).get();
    for (const x of s.docs) {
      await transaction(async (tx) => {
        const y = await tx.get(x.ref);
        if (y.get('statut') !== 'publiee' || !passe(y.get('expireLe'), maintenant)) return;
        const version = y.get('version') + 1;
        tx.update(x.ref, { statut: 'expiree', version, majLe: m });
        annoncerDispo(tx, x.id, version, maintenant);
        prevenir(tx, maintenant, { cle: `expiree:${x.id}:${version}`, type: 'expiration', lien: { ecran: 'opportunites', id: x.id }, uids: [y.get('uid')], detail: { expiree: 1 } });
      });
    }
    return s.size === 100 ? encore('') : suivante();
  }
  if (etape === 'offres') {
    const s = await rs('offres').where('statut', '==', 'publiee').where('limite', '<=', m).limit(100).get();
    for (const x of s.docs) await transaction(async (tx) => { if ((await tx.get(x.ref)).get('statut') === 'publiee') clore(tx, x.id, 'expiree', maintenant); });
    return s.size === 100 ? encore('') : suivante();
  }
  if (etape === 'rappels') {
    const s = await rs('disponibilites').where('statut', '==', 'publiee').where('expireLe', '>', m).where('expireLe', '<=', ts(plusJours(maintenant, 3))).limit(400).get();
    for (const x of s.docs) {
      const lot = db.batch();
      prevenir(lot, maintenant, { cle: `bientot:${x.id}:${versDate(x.get('expireLe'))!.getTime()}`, type: 'expiration', lien: { ecran: 'opportunites', id: x.id }, uids: [x.get('uid')], detail: { expiree: 0 } });
      await lot.commit().catch((e: { code?: unknown }) => { if (e.code !== 6) throw e; });
    }
    return suivante();
  }
  if (etape === 'profils') {
    // Un accès daté prend fin sans qu'aucune écriture ne le signale.
    let q = rs('profils').where('verifie', '==', true).orderBy(FieldPath.documentId()).limit(PAGE);
    if (apres) q = q.startAfter(apres);
    const s = await q.get();
    for (let i = 0; i < s.size; i += 20) await Promise.all(s.docs.slice(i, i + 20).map(async (p) => { if (!(await affiliations(p.id, maintenant)).length) await verifierEnseignant(p.id, maintenant); }));
    return s.size === PAGE ? encore(s.docs[PAGE - 1].id) : suivante();
  }
  if (etape === 'recruteurs') {
    const s = await db.collectionGroup('members').where('accesAu', '<=', m).where('accesAu', '>', ts(plusJours(maintenant, -3))).limit(400).get();
    for (const x of s.docs) await verifierRecruteur(x.ref.parent.parent!.id, x.id, maintenant);
    return suivante();
  }
  if (etape === 'resumes') {
    let q = rs('profils').where('mode', '==', 'resume').where('alertes', '==', true).orderBy(FieldPath.documentId()).limit(PAGE);
    if (apres) q = q.startAfter(apres);
    const s = await q.get(), depuis = ts(plusJours(maintenant, -1));
    const lot = db.batch();
    for (const p of s.docs) {
      const n = (await boite(p.id).where('type', '==', 'offre').where('lu', '==', false).where('creeLe', '>', depuis).count().get()).data().count;
      if (n) prevenir(lot, maintenant, { cle: `resume:${jour}:${p.id}`, type: 'resume', lien: { ecran: 'opportunites', id: '' }, uids: [p.id], detail: { offres: n } });
    }
    await lot.commit().catch((e: { code?: unknown }) => { if (e.code !== 6) throw e; });
    return s.size === PAGE ? encore(s.docs[PAGE - 1].id) : suivante();
  }
  if (etape === 'avis') {
    const s = await db.collectionGroup('notifications').where('expireLe', '<=', m).limit(400).get();
    const lot = db.batch();
    s.docs.forEach((x) => lot.delete(x.ref));
    await lot.commit();
    return s.size === 400 ? encore('') : suivante();
  }
  await nettoyer(maintenant);
  return suivante();
});
export async function quotidien(maintenant: Date) {
  const jour = maintenant.toISOString().slice(0, 10), lot = db.batch();
  deposer(lot, 'reseau.quotidien', jour, { jour }, maintenant);
  await lot.commit().catch((e: { code?: unknown }) => { if (e.code !== 6) throw e; });
}
